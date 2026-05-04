module main;

import std.stdio;
import std.path;
import std.file;
import std.string;
import std.process;
import std.concurrency;
import core.thread;
import std.zip;
import std.conv;


// Accepted Arguments List:
//  -of     Filename of the output binary. main.exe by default
//  -op     Full path of the output binary. <cwd>\main.exe by default
//  -vk     Enables Vulkan validation layers
//  -s      Enables shader compilation
//  -a      Builds everything clean
//  -d      Build for debugging.
//  -r      Build for release. Overwrites all other build-related arguments
//  -l      Specifies logging flags: 0: none, 1: info, 2: warning, 4: error


shared bool build_all = false;   // Deletes all build files and compiled shaders
shared bool build_shaders = false; // Deletes only compiled shaders
shared bool build_debug = false; 
shared bool build_release = false;
shared bool vulkan_validation = false;

shared string working_dir;
shared string output_file;

shared string dir_src;
shared string dir_build;
shared string dir_build_shaders;
shared string dir_tools;
shared string dir_lib;
shared string dir_resources;

shared string d_compiler;
shared string glsl_compiler;
shared string slang_compiler;
shared string slangc_compiler;


int main(string[] args) {
    string exe_path = thisExePath();
    working_dir = exe_path[0..(lastIndexOf(exe_path, '\\') + 1)];

    output_file = working_dir ~ "main.exe";

    for (uint i = 0; i < args.length; i++) {
        string arg = args[i];
        if (arg[0] != '-') continue;

        bool has_next = i < (args.length - 1);

        switch (arg) {
            case "-of": {
                if (!has_next) continue;
                output_file = working_dir ~ args[i + 1];
                break;
            }
            case "-op": {
                if (!has_next) continue;
                output_file = args[i + 1];
                break;
            }
            case "-l": {
                if (!has_next) continue;
                int value = LOGMODE_ALL;
                try { value = to!int(args[i + 1]) & 7; } 
                catch (Exception e) { continue; }
                logmode = value;
                break;
            }
            case "-a": {
                build_all = true;
                break;
            }
            case "-vk": {
                vulkan_validation = true;
                break;
            }
            case "-s": {
                build_shaders = true;
                break;
            }
            case "-d": {
                build_debug = true;
                break;
            }
            case "-r": {
                build_release = true;
                break;
            }
            default: {
                writeln("Unrecognized argument: ", arg);
                break;
            }
        }
    }

    if (build_all) build_shaders = true;
    if (build_release) {
        build_all = true;
        build_shaders = true;
        build_debug = false;
        vulkan_validation = false;
    }

    dir_src = working_dir ~ "src\\";
    dir_build = working_dir ~ "build\\";
    dir_build_shaders = dir_build ~ "generated\\shaders\\";
    dir_tools = working_dir ~ "tools\\";
    dir_lib = working_dir ~ "lib\\";
    dir_resources = working_dir ~ "resources\\";

    d_compiler = dir_tools ~ "compiler\\windows\\bin\\ldc2.exe";
    glsl_compiler = dir_tools ~ "glslangValidator\\glslangValidator.exe";
    slang_compiler = dir_tools ~ "slang\\slang.exe";
    slangc_compiler = dir_tools ~ "slang\\slangc.exe";

    // Check if all tools are available:
    if (!exists(d_compiler)) {
        mkdirRecurse(dir_tools ~ "compiler");
        mkdirRecurse(dir_tools ~ "tmp");

        // 7Zip is a prerequisite for this!
        string file_7zip = dir_tools ~ "\\tmp\\7z.exe";
        string link_7zip = "https://github.com/ip7z/7zip/releases/download/26.01/7zr.exe";
        log_info("Downloading 7Zip");
        download(link_7zip, file_7zip);

        string link = "https://github.com/ldc-developers/ldc/releases/download/v1.42.0/ldc2-1.42.0-windows-x64.7z";
        string target_file = dir_tools ~ "tmp\\ldc2_windows.7z";
        log_info("Downloading ldc2");
        download(link, target_file);

        log_info("Unzipping ldc2");
        string[] cmd = [file_7zip, "x", target_file, "-o" ~ dir_tools ~ "compiler"];
        auto result = execute(cmd);

        std.file.rename(dir_tools ~ "compiler\\ldc2-1.42.0-windows-x64", dir_tools ~ "compiler\\windows");
    }
    if (!exists(glsl_compiler)) {
        mkdirRecurse(dir_tools ~ "glslangValidator");
        mkdirRecurse(dir_tools ~ "tmp");
        
        string link = "https://github.com/KhronosGroup/glslang/releases/download/main-tot/glslang-master-windows-Release.zip";
        string target_file = dir_tools ~ "tmp\\glslang.zip";
        log_info("Downloading glslang");
        download(link, target_file);
        log_info("Unzipping glslang");
        unzip_file(target_file, dir_tools ~ "tmp\\glslang\\");
        log_info("Copying glslang");
        copy(dir_tools ~ "tmp\\glslang\\bin\\glslangValidator.exe", glsl_compiler);
    }
    if (!exists(slang_compiler) || !exists(slangc_compiler)) {
        mkdirRecurse(dir_tools ~ "slang");
        mkdirRecurse(dir_tools ~ "tmp");
        
        string link = "https://github.com/shader-slang/slang/releases/download/v2026.7.1/slang-2026.7.1-windows-x86_64.zip";
        string target_file = dir_tools ~ "tmp\\slang.zip";
        log_info("Downloading slang");
        download(link, target_file);
        log_info("Unzipping slang");
        unzip_file(target_file, dir_tools ~ "tmp\\slang\\");
        log_info("Copying slang");
        copy(dir_tools ~ "tmp\\slang\\bin\\slang.exe", slang_compiler);
        copy(dir_tools ~ "tmp\\slang\\bin\\slangc.exe", slangc_compiler);
    }
    if(exists(dir_tools ~ "tmp")) rmdirRecurse(dir_tools ~ "tmp");

    // Initial cleanup
    if (build_all && exists(dir_build)) rmdirRecurse(dir_build);
    if (build_shaders && exists(dir_build_shaders)) {
        foreach(file; dirEntries(dir_build_shaders, SpanMode.depth)) {
            if (exists(file) && extension(file) == ".spv") { remove(file); }
        }
    }
    if (exists(working_dir ~ "main.exe")) remove(working_dir ~ "main.exe");

    // Setup for compilation
    if (!exists(dir_build_shaders)) mkdirRecurse(dir_build_shaders);

    if (build_shaders) {
        // Copy glsl files to the build directory.
        foreach(file; dirEntries(dir_src, SpanMode.depth)) {
            if (exists(file) && extension(file) == ".glsl") { 
                string file_name = file[(lastIndexOf(file, '\\') + 1)..$];
                string new_file = dir_build_shaders ~ file_name;
                copy(file, new_file);
            }
        }
    }

    // Compilation
    if (build_shaders) compile_shaders();
    compile_program();

    return 0;
}


int compile_shaders() {
    foreach (file; dirEntries(dir_src, SpanMode.depth)) {
        if (!exists(file)) continue;

        string ext = extension(file);
        shared string filepath = file;

        //if      (ext == ".slang") spawn(&compile_slang_shader,  filepath);
        //else if (ext == ".vert")  spawn(&compile_glsl_shader,   filepath);
        //else if (ext == ".frag")  spawn(&compile_glsl_shader,   filepath);
        //else if (ext == ".comp")  spawn(&compile_glsl_shader,   filepath);
        if (ext == ".slang") {
            int result = compile_slang_shader(filepath);
            if (result != 0) return 1;
        }
        else if (ext == ".vert" || ext == ".frag" || ext == ".comp") {
            int result = compile_glsl_shader(filepath);
            compile_glsl_shader(filepath);
            if (result != 0) return 1;
        }
    }

    //thread_joinAll();

    return 0;
}

int compile_slang_shader(string file) {    
    string ext = extension(file);
    string name = baseName(file, ext);

    string output_file_vert = dir_build_shaders ~ name ~ "_vert.spv";
    string[] cmd_vert = [slangc_compiler, 
        file,
        "-profile", "glsl_460",
        "-target", "spirv",
        "-I", dir_build_shaders,
        "-entry", "vert_main",
        "-o", output_file_vert,
    ];
    auto result_vert = execute(cmd_vert);

    string output_file_frag = dir_build_shaders ~ name ~ "_frag.spv";
    string[] cmd_frag = [slangc_compiler, 
        file,
        "-profile", "glsl_460",
        "-target", "spirv",
        "-I", dir_build_shaders,
        "-entry", "frag_main",
        "-o", output_file_frag,
    ];
    auto result_frag = execute(cmd_frag);

    if (result_vert.status + result_frag.status == 0) return 0;

    if (result_vert.status != 0) { log_err("Slang: " ~ result_vert.output); return result_vert.status; }
    if (result_frag.status != 0) { log_err("Slang: " ~ result_frag.output); return result_frag.status; }

    return 1;
}

int compile_glsl_shader(string file) {
    string ext = extension(file);
    string name = baseName(file, ext);
    ext = ext[1..$];

    string output_file_spv = dir_build_shaders ~ name ~ "_" ~ ext ~ ".spv";

    string[] cmd = [glsl_compiler, 
        "-V", "--target-env", "vulkan1.2",
        "-I" ~ dir_build_shaders,
        file, "-o", output_file_spv
    ];
    auto result = execute(cmd);

    if (result.status != 0) log_err("glslangValidator: " ~ result.output);

    return result.status;
}


int compile_program() {
    string[] cmd = [d_compiler, "-betterC", "-static"];

    foreach (file; dirEntries(dir_src, SpanMode.depth)) {
        if (exists(file) && extension(file) == ".d") {
            cmd ~= file;
        }
    }

    cmd ~= [
        "-L" ~ dir_lib ~ "vulkan\\vulkan-1.lib", 
        "-L" ~ dir_lib ~ "zlib\\libzs_x64.a",
        "-J" ~ dir_build_shaders, 
        "-J" ~ dir_resources
    ];

    if (build_debug)        cmd ~= ["-g", "--gc", "-O0", "-disable-inlining", "--d-debug"];
    if (vulkan_validation)  cmd ~= ["-version=vulkan_validation"];
    if (build_release)      cmd ~= ["-O3"];

    cmd ~= ["-of=" ~ output_file];

    auto result = execute(cmd);

    if (result.status != 0) {
        log_err("LDC2: " ~ result.output);
        return result.status;
    }

    return 0;
}



int unzip_file(string zipfile, string output_dir) {
    auto archive = new ZipArchive(read(zipfile));

    foreach(name, entry; archive.directory) {
        auto out_path = buildPath(output_dir, name);
        if (out_path[($-1)..$] == "/") continue;

        mkdirRecurse(dirName(out_path));

        ubyte[] bytes = archive.expand(entry);
        std.file.write(out_path, bytes);
    }

    return 0;
}


alias Logmode = int;
enum Logmode LOGMODE_NONE = 0;
enum Logmode LOGMODE_INFO = 1;
enum Logmode LOGMODE_WARNING = 2;
enum Logmode LOGMODE_ERROR = 4;
enum Logmode LOGMODE_ALL = 7;

Logmode logmode = LOGMODE_ALL;


int log_info(string message) {
    if ((logmode & LOGMODE_INFO) != 0) writeln("INFO: ", message);
    return 0;
}

int log_warn(string message) {
    if ((logmode & LOGMODE_WARNING) != 0) writeln("WARNING: ", message);
    return 0;
}

int log_err(string message) {
    if ((logmode & LOGMODE_ERROR) != 0) writeln("ERROR: ", message);
    return 0;
}


int download(string link, string file) {
    string[] cmd = ["curl", "-L", "--retry", "3", link, "-o", file];
    auto result = execute(cmd);
    return result.status;
}
