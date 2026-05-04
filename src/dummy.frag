#version 460
#extension GL_ARB_separate_shader_objects : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_GOOGLE_include_directive : enable

#include "dummy.glsl"

const float PI = acos(-1.0);
const float PI2 = PI * 2.0;

layout(set = 1, binding = 2) uniform texture2D textures[64];
layout(set = 1, binding = 3) uniform sampler samplers[4];

layout (push_constant) uniform PushConstants {
    uint buffer_app_data_index;

    uint color;

    vec2 a;
    vec2 b;
};

layout (location = 0) out vec4 out_color;


void main() {
    out_color = vec4(0.0, 0.0, 0.0, 1.0);
    out_color.r = float(color & 0xFF) / 255.0;
    out_color.g = float((color & 0xFF00) >> 8) / 255.0;
    out_color.b = float((color & 0xFF0000) >> 16) / 255.0;
}
