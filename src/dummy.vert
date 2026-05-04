#version 460
#extension GL_ARB_separate_shader_objects : enable
#extension GL_EXT_nonuniform_qualifier : enable
#extension GL_GOOGLE_include_directive : enable

#include "dummy.glsl"

layout(set = 0, binding = 0) uniform UBO_DYNAMIC { float dumdum; } ubo_dynamic[4];
layout(set = 0, binding = 1) readonly buffer SBO_DYNAMIC { uint dummy; } misc_buffer[4];

layout(set = 1, binding = 0) uniform UBO_STATIC { uint dummy; } ubo[4];
layout(set = 1, binding = 1) readonly buffer SBO_STATIC { uint dummy; } sbo[16];
layout(set = 1, binding = 2) uniform texture2D textures[64];
layout(set = 1, binding = 3) uniform sampler samplers[4];

layout (push_constant) uniform PushConstants {
    uint buffer_app_data_index;

    uint color;
    vec2 a;
    vec2 b;
};


void main() {
//    AppData app = ubo_dynamic[buffer_app_data_index].app_data;

    vec4 pos;
    if (gl_VertexIndex == 0) pos = vec4(a ,0.5, 1.0);
    if (gl_VertexIndex == 1) pos = vec4(b ,0.5, 1.0);

  //  gl_Position = app.camera_viewproj * pos;
    gl_Position = pos;
}
