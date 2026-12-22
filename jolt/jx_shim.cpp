// jx_shim: a tiny C API over JoltPhysics for the machin engine: one world, one terrain tile, one ship body.
// Coordinates in/out are world doubles; internally Jolt works around a floating origin so float precision stays fine.
#include <Jolt/Jolt.h>
#include <Jolt/RegisterTypes.h>
#include <Jolt/Core/Factory.h>
#include <Jolt/Core/TempAllocator.h>
#include <Jolt/Core/JobSystemSingleThreaded.h>
#include <Jolt/Physics/PhysicsSettings.h>
#include <Jolt/Physics/PhysicsSystem.h>
#include <Jolt/Physics/Collision/Shape/BoxShape.h>
#include <Jolt/Physics/Collision/Shape/HeightFieldShape.h>
#include <Jolt/Physics/Collision/ContactListener.h>
#include <Jolt/Physics/Body/BodyCreationSettings.h>
#include <Jolt/Physics/Body/BodyActivationListener.h>
#include <cstdio>
#include <cmath>
#include <vector>
using namespace JPH;
using namespace JPH::literals;

namespace {
namespace Layers { static constexpr ObjectLayer NON_MOVING = 0; static constexpr ObjectLayer MOVING = 1; static constexpr ObjectLayer NUM = 2; }
namespace BPL { static constexpr BroadPhaseLayer NON_MOVING(0); static constexpr BroadPhaseLayer MOVING(1); static constexpr uint NUM = 2; }

class OLPF : public ObjectLayerPairFilter {
public:
    bool ShouldCollide(ObjectLayer a, ObjectLayer b) const override { return (a == Layers::MOVING) || (b == Layers::MOVING); }
};
class BPLI : public BroadPhaseLayerInterface {
public:
    uint GetNumBroadPhaseLayers() const override { return BPL::NUM; }
    BroadPhaseLayer GetBroadPhaseLayer(ObjectLayer l) const override { return l == Layers::NON_MOVING ? BPL::NON_MOVING : BPL::MOVING; }
};
class OVBPLF : public ObjectVsBroadPhaseLayerFilter {
public:
    bool ShouldCollide(ObjectLayer l, BroadPhaseLayer b) const override { return l == Layers::MOVING || b == BPL::MOVING; }
};

PhysicsSystem* g_ps = nullptr;
TempAllocatorImpl* g_temp = nullptr;
JobSystemSingleThreaded* g_jobs = nullptr;
BPLI g_bpli; OVBPLF g_ovbplf; OLPF g_olpf;
BodyID g_ship, g_terrain;
bool g_have_ship = false, g_have_terrain = false;
double g_ox = 0.0, g_oz = 0.0;       // floating origin
double g_impact = 0.0;               // largest approach speed of a new contact since the last query
bool g_inited = false;

class Listener : public ContactListener {
public:
    void OnContactAdded(const Body& a, const Body& b, const ContactManifold& m, ContactSettings&) override {
        const Body& ship = (a.GetID() == g_ship) ? a : b;
        if (ship.GetID() != g_ship) return;
        Vec3 n = m.mWorldSpaceNormal;
        double s = std::fabs(ship.GetLinearVelocity().Dot(n));
        if (s > g_impact) g_impact = s;
    }
};
Listener g_listener;
}

extern "C" {

int jx_init() {
    if (g_inited) return 1;
    RegisterDefaultAllocator();
    Factory::sInstance = new Factory();
    RegisterTypes();
    g_temp = new TempAllocatorImpl(24 * 1024 * 1024);
    g_jobs = new JobSystemSingleThreaded(cMaxPhysicsJobs);
    g_inited = true;
    return 1;
}

void jx_world_reset(double gravity) {
    jx_init();
    if (g_ps) { delete g_ps; g_ps = nullptr; }
    g_ps = new PhysicsSystem();
    g_ps->Init(64, 0, 64, 64, g_bpli, g_ovbplf, g_olpf);
    g_ps->SetGravity(Vec3(0.0f, (float)gravity, 0.0f));
    g_ps->SetContactListener(&g_listener);
    g_have_ship = false; g_have_terrain = false; g_ox = 0.0; g_oz = 0.0; g_impact = 0.0;
}

// replace the static terrain tile: n x n height samples (row major, z rows), world origin (ox,oz) of sample (0,0), cell size
int jx_set_terrain(double ox, double oz, double cell, int n, const float* heights) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    if (g_have_terrain) { bi.RemoveBody(g_terrain); bi.DestroyBody(g_terrain); g_have_terrain = false; }
    HeightFieldShapeSettings hs;
    hs.mSampleCount = (uint32)n;
    hs.mBlockSize = 2;
    hs.mBitsPerSample = 8;
    hs.mScale = Vec3((float)cell, 1.0f, (float)cell);
    hs.mOffset = Vec3(0, 0, 0);
    hs.mHeightSamples.assign(heights, heights + (size_t)n * n);
    ShapeSettings::ShapeResult r = hs.Create();
    if (r.HasError()) { std::fprintf(stderr, "jolt heightfield: %s\n", r.GetError().c_str()); return 0; }
    BodyCreationSettings bs(r.Get(), RVec3((float)(ox - g_ox), 0.0f, (float)(oz - g_oz)), Quat::sIdentity(), EMotionType::Static, Layers::NON_MOVING);
    bs.mFriction = 0.7f;
    bs.mRestitution = 0.05f;
    g_terrain = bi.CreateAndAddBody(bs, EActivation::DontActivate);
    g_have_terrain = true;
    return 1;
}

// recentre the floating origin: all bodies and the terrain are expressed relative to it
void jx_set_origin(double ox, double oz) {
    double dx = ox - g_ox, dz = oz - g_oz;
    g_ox = ox; g_oz = oz;
    if (g_have_ship) {
        BodyInterface& bi = g_ps->GetBodyInterface();
        RVec3 p = bi.GetPosition(g_ship);
        bi.SetPosition(g_ship, RVec3(p.GetX() - (float)dx, p.GetY(), p.GetZ() - (float)dz), EActivation::Activate);
    }
}

int jx_ship_create(double hx, double hy, double hz, double mass, double x, double y, double z,
                   double qx, double qy, double qz, double qw, double vx, double vy, double vz) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    if (g_have_ship) { bi.RemoveBody(g_ship); bi.DestroyBody(g_ship); g_have_ship = false; }
    BoxShapeSettings ss(Vec3((float)hx, (float)hy, (float)hz), 0.05f);
    ShapeSettings::ShapeResult r = ss.Create();
    if (r.HasError()) return 0;
    BodyCreationSettings bs(r.Get(), RVec3((float)(x - g_ox), (float)y, (float)(z - g_oz)), Quat((float)qx, (float)qy, (float)qz, (float)qw), EMotionType::Dynamic, Layers::MOVING);
    bs.mOverrideMassProperties = EOverrideMassProperties::CalculateInertia;
    bs.mMassPropertiesOverride.mMass = (float)mass;
    bs.mAllowSleeping = false;
    bs.mFriction = 0.6f;
    bs.mRestitution = 0.1f;
    bs.mLinearDamping = 0.0f;
    bs.mAngularDamping = 0.0f;
    bs.mMaxLinearVelocity = 900.0f;
    bs.mMaxAngularVelocity = 12.0f;
    bs.mMotionQuality = EMotionQuality::LinearCast;
    g_ship = bi.CreateAndAddBody(bs, EActivation::Activate);
    bi.SetLinearVelocity(g_ship, Vec3((float)vx, (float)vy, (float)vz));
    g_have_ship = true;
    return 1;
}

// world-space force (N) and torque (N m) for the next step
void jx_ship_force(double fx, double fy, double fz, double tx, double ty, double tz) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    bi.AddForce(g_ship, Vec3((float)fx, (float)fy, (float)fz));
    bi.AddTorque(g_ship, Vec3((float)tx, (float)ty, (float)tz));
}

void jx_step(double dt) {
    g_ps->Update((float)dt, 1, g_temp, g_jobs);
}

// 13 doubles: position (world), quaternion xyzw, linear velocity, angular velocity (world)
void jx_ship_state(double* o) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    RVec3 p = bi.GetPosition(g_ship);
    Quat q = bi.GetRotation(g_ship);
    Vec3 v = bi.GetLinearVelocity(g_ship);
    Vec3 w = bi.GetAngularVelocity(g_ship);
    o[0] = (double)p.GetX() + g_ox; o[1] = (double)p.GetY(); o[2] = (double)p.GetZ() + g_oz;
    o[3] = q.GetX(); o[4] = q.GetY(); o[5] = q.GetZ(); o[6] = q.GetW();
    o[7] = v.GetX(); o[8] = v.GetY(); o[9] = v.GetZ();
    o[10] = w.GetX(); o[11] = w.GetY(); o[12] = w.GetZ();
}

void jx_ship_set_velocity(double vx, double vy, double vz, double wx, double wy, double wz) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    bi.SetLinearVelocity(g_ship, Vec3((float)vx, (float)vy, (float)vz));
    bi.SetAngularVelocity(g_ship, Vec3((float)wx, (float)wy, (float)wz));
}

void jx_ship_teleport(double x, double y, double z, double qx, double qy, double qz, double qw) {
    BodyInterface& bi = g_ps->GetBodyInterface();
    bi.SetPositionAndRotation(g_ship, RVec3((float)(x - g_ox), (float)y, (float)(z - g_oz)), Quat((float)qx, (float)qy, (float)qz, (float)qw), EActivation::Activate);
}

// largest contact approach speed since the last call (m/s), then reset
double jx_impact() { double s = g_impact; g_impact = 0.0; return s; }

}
