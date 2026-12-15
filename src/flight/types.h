#pragma once

// Plain math for the flight model. No Godot types.
// World and body axes match Godot: +X right, +Y up, +Z back. Nose is -Z.

#include <cmath>
#include <cstdint>

namespace yardfpv {

constexpr float kPi = 3.14159265358979323846f;
constexpr float kGravity = 9.80665f;

inline float clampf(float v, float lo, float hi) {
	if (v < lo) {
		return lo;
	}
	if (v > hi) {
		return hi;
	}
	return v;
}

inline float deg2rad(float deg) {
	return deg * (kPi / 180.f);
}

inline float rad2deg(float rad) {
	return rad * (180.f / kPi);
}

inline bool is_finite_f(float v) {
	return v == v && v < 1.0e30f && v > -1.0e30f;
}

struct Vec3 {
	float x = 0.f;
	float y = 0.f;
	float z = 0.f;

	Vec3() = default;
	Vec3(float px, float py, float pz) : x(px), y(py), z(pz) {}

	Vec3 operator+(const Vec3 &o) const { return {x + o.x, y + o.y, z + o.z}; }
	Vec3 operator-(const Vec3 &o) const { return {x - o.x, y - o.y, z - o.z}; }
	Vec3 operator-() const { return {-x, -y, -z}; }
	Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }
	Vec3 operator/(float s) const { return {x / s, y / s, z / s}; }

	float dot(const Vec3 &o) const { return x * o.x + y * o.y + z * o.z; }

	Vec3 cross(const Vec3 &o) const {
		return {y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x};
	}

	float length_sq() const { return dot(*this); }

	float length() const { return std::sqrt(length_sq()); }

	Vec3 normalized() const {
		float len = length();
		if (len < 1.0e-8f) {
			return {};
		}
		return *this / len;
	}

	bool is_finite() const { return is_finite_f(x) && is_finite_f(y) && is_finite_f(z); }
};

inline Vec3 operator*(float s, const Vec3 &v) {
	return v * s;
}

// Hamilton quaternion, body-to-world. Identity is (0,0,0,1).
struct Quat {
	float x = 0.f;
	float y = 0.f;
	float z = 0.f;
	float w = 1.f;

	static Quat identity() { return {}; }

	Quat conjugate() const { return {-x, -y, -z, w}; }

	float length_sq() const { return x * x + y * y + z * z + w * w; }

	Quat normalized() const {
		float n2 = length_sq();
		if (n2 < 1.0e-12f) {
			return identity();
		}
		float inv = 1.f / std::sqrt(n2);
		return {x * inv, y * inv, z * inv, w * inv};
	}

	bool is_finite() const {
		return is_finite_f(x) && is_finite_f(y) && is_finite_f(z) && is_finite_f(w);
	}

	// Rotation vector in radians (axis * angle), body frame.
	static Quat from_rotvec(const Vec3 &rot) {
		float angle = rot.length();
		if (angle < 1.0e-8f) {
			return Quat{rot.x * 0.5f, rot.y * 0.5f, rot.z * 0.5f, 1.f}.normalized();
		}
		float half = angle * 0.5f;
		float s = std::sin(half) / angle;
		return {rot.x * s, rot.y * s, rot.z * s, std::cos(half)};
	}
};

inline Quat operator*(const Quat &a, const Quat &b) {
	return {
		a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
		a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
		a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
		a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z,
	};
}

inline Vec3 rotate(const Quat &q, const Vec3 &v) {
	Quat p{v.x, v.y, v.z, 0.f};
	Quat r = q * p * q.conjugate();
	return {r.x, r.y, r.z};
}

} // namespace yardfpv
