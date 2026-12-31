use std::ffi::{CStr, CString, c_char, c_void};
use std::ptr;

use jni_sys::{JNI_ABORT, JNIEnv, jclass, jfloatArray, jint, jlong, jstring};

use crate::{
    ea_tinyasr_free, ea_tinyasr_load_file, ea_tinyasr_pin_big_cores, ea_tinyasr_session_finish,
    ea_tinyasr_session_free, ea_tinyasr_session_new, ea_tinyasr_session_push,
    ea_tinyasr_session_set_context, ea_tinyasr_set_para_file, ea_tinyasr_set_threads,
    ea_tinyasr_version, ea_tinylid_detect, ea_tinylid_free, ea_tinylid_load_file,
    ea_tinylid_set_threads, ea_tinylid_set_vad_file,
};

unsafe fn jstring_to_cstring(env: *mut JNIEnv, js: jstring) -> Option<CString> {
    if env.is_null() || js.is_null() {
        return None;
    }
    let funcs = unsafe { (**env).GetStringUTFChars? };
    let release = unsafe { (**env).ReleaseStringUTFChars? };
    let raw = unsafe { funcs(env, js, ptr::null_mut()) };
    if raw.is_null() {
        return None;
    }
    let result = unsafe { CStr::from_ptr(raw) }.to_owned();
    unsafe { release(env, js, raw) };
    Some(result)
}

unsafe fn c_ptr_to_jstring(env: *mut JNIEnv, ptr_cstr: *const c_char) -> jstring {
    if env.is_null() || ptr_cstr.is_null() {
        return ptr::null_mut();
    }
    let Some(new_str) = (unsafe { (**env).NewStringUTF }) else {
        return ptr::null_mut();
    };
    unsafe { new_str(env, ptr_cstr) }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeVersion(
    _env: *mut JNIEnv,
    _cls: jclass,
) -> jint {
    unsafe { ea_tinyasr_version() as jint }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativePinBigCores(
    _env: *mut JNIEnv,
    _cls: jclass,
) -> jint {
    unsafe { ea_tinyasr_pin_big_cores() as jint }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeLoadModel(
    env: *mut JNIEnv,
    _cls: jclass,
    asr_path: jstring,
    vad_path: jstring,
    para_path: jstring,
) -> jlong {
    let Some(asr_c) = (unsafe { jstring_to_cstring(env, asr_path) }) else {
        return 0;
    };
    let Some(vad_c) = (unsafe { jstring_to_cstring(env, vad_path) }) else {
        return 0;
    };
    let mut err = [0u8; 512];
    let model = unsafe {
        ea_tinyasr_load_file(
            asr_c.as_ptr(),
            vad_c.as_ptr(),
            err.as_mut_ptr() as *mut c_char,
            err.len(),
        )
    };
    if model.is_null() {
        return 0;
    }

    let threads = unsafe { ea_tinyasr_pin_big_cores() }.clamp(1, 4) as u32;
    unsafe { ea_tinyasr_set_threads(model, threads) };

    if let Some(para_c) = unsafe { jstring_to_cstring(env, para_path) } {
        if !para_c.as_bytes().is_empty() {
            let mut perr = [0u8; 256];
            unsafe {
                ea_tinyasr_set_para_file(
                    model,
                    para_c.as_ptr(),
                    perr.as_mut_ptr() as *mut c_char,
                    perr.len(),
                );
            }
        }
    }

    model as jlong
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeFreeModel(
    _env: *mut JNIEnv,
    _cls: jclass,
    model_ptr: jlong,
) {
    if model_ptr != 0 {
        unsafe { ea_tinyasr_free(model_ptr as *mut c_void) };
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeStartSession(
    env: *mut JNIEnv,
    _cls: jclass,
    model_ptr: jlong,
    lang: jstring,
    context_title: jstring,
    context_desc: jstring,
) -> jlong {
    if model_ptr == 0 {
        return 0;
    }
    let Some(lang_c) = (unsafe { jstring_to_cstring(env, lang) }) else {
        return 0;
    };
    let mut err = [0u8; 512];
    let session = unsafe {
        ea_tinyasr_session_new(
            model_ptr as *const c_void,
            lang_c.as_ptr(),
            None,
            4,
            0,
            err.as_mut_ptr() as *mut c_char,
            err.len(),
        )
    };
    if session.is_null() {
        return 0;
    }

    let title_c = unsafe { jstring_to_cstring(env, context_title) };
    let desc_c = unsafe { jstring_to_cstring(env, context_desc) };
    if title_c.is_some() || desc_c.is_some() {
        unsafe {
            ea_tinyasr_session_set_context(
                session,
                title_c.as_ref().map_or(ptr::null(), |s| s.as_ptr()),
                desc_c.as_ref().map_or(ptr::null(), |s| s.as_ptr()),
                ptr::null(),
                1.5,
            );
        }
    }

    session as jlong
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativePushAudio(
    env: *mut JNIEnv,
    _cls: jclass,
    session_ptr: jlong,
    pcm: jfloatArray,
    length: jint,
) -> jstring {
    if env.is_null() || session_ptr == 0 || pcm.is_null() || length <= 0 {
        return ptr::null_mut();
    }
    let Some(get_len) = (unsafe { (**env).GetArrayLength }) else {
        return ptr::null_mut();
    };
    let Some(get_elems) = (unsafe { (**env).GetFloatArrayElements }) else {
        return ptr::null_mut();
    };
    let Some(rel_elems) = (unsafe { (**env).ReleaseFloatArrayElements }) else {
        return ptr::null_mut();
    };

    let arr_len = unsafe { get_len(env, pcm) };
    let clamped = length.min(arr_len);
    if clamped <= 0 {
        return ptr::null_mut();
    }

    let buf = unsafe { get_elems(env, pcm, ptr::null_mut()) };
    if buf.is_null() {
        return ptr::null_mut();
    }

    let out_cstr = unsafe {
        ea_tinyasr_session_push(session_ptr as *mut c_void, buf as *const f32, clamped as usize)
    };
    let result = unsafe { c_ptr_to_jstring(env, out_cstr) };
    unsafe { rel_elems(env, pcm, buf, JNI_ABORT) };
    result
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeFinishSession(
    env: *mut JNIEnv,
    _cls: jclass,
    session_ptr: jlong,
) -> jstring {
    if session_ptr == 0 {
        return ptr::null_mut();
    }
    let out_cstr = unsafe { ea_tinyasr_session_finish(session_ptr as *mut c_void) };
    unsafe { c_ptr_to_jstring(env, out_cstr) }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeFreeSession(
    _env: *mut JNIEnv,
    _cls: jclass,
    session_ptr: jlong,
) {
    if session_ptr != 0 {
        unsafe { ea_tinyasr_session_free(session_ptr as *mut c_void) };
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeLoadLid(
    env: *mut JNIEnv,
    _cls: jclass,
    lid_path: jstring,
    vad_path: jstring,
) -> jlong {
    let Some(lid_c) = (unsafe { jstring_to_cstring(env, lid_path) }) else {
        return 0;
    };
    let lid = unsafe { ea_tinylid_load_file(lid_c.as_ptr()) };
    if lid.is_null() {
        return 0;
    }
    let threads = unsafe { ea_tinyasr_pin_big_cores() }.clamp(1, 4) as u32;
    unsafe { ea_tinylid_set_threads(lid, threads) };

    if let Some(vad_c) = unsafe { jstring_to_cstring(env, vad_path) } {
        if !vad_c.as_bytes().is_empty() {
            unsafe { ea_tinylid_set_vad_file(lid, vad_c.as_ptr()) };
        }
    }
    lid as jlong
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeDetectLanguage(
    env: *mut JNIEnv,
    _cls: jclass,
    lid_ptr: jlong,
    pcm: jfloatArray,
    length: jint,
    candidates_csv: jstring,
) -> jstring {
    if env.is_null() || lid_ptr == 0 || pcm.is_null() || length <= 0 {
        return ptr::null_mut();
    }
    let Some(cand_c) = (unsafe { jstring_to_cstring(env, candidates_csv) }) else {
        return ptr::null_mut();
    };
    let Some(get_len) = (unsafe { (**env).GetArrayLength }) else {
        return ptr::null_mut();
    };
    let Some(get_elems) = (unsafe { (**env).GetFloatArrayElements }) else {
        return ptr::null_mut();
    };
    let Some(rel_elems) = (unsafe { (**env).ReleaseFloatArrayElements }) else {
        return ptr::null_mut();
    };

    let arr_len = unsafe { get_len(env, pcm) };
    let clamped = length.min(arr_len);
    if clamped <= 0 {
        return ptr::null_mut();
    }

    let buf = unsafe { get_elems(env, pcm, ptr::null_mut()) };
    if buf.is_null() {
        return ptr::null_mut();
    }

    let mut lang_out = [0u8; 64];
    let mut prob: f32 = 0.0;
    let status = unsafe {
        ea_tinylid_detect(
            lid_ptr as *const c_void,
            buf as *const f32,
            clamped as usize,
            cand_c.as_ptr(),
            lang_out.as_mut_ptr() as *mut c_char,
            lang_out.len(),
            &mut prob,
        )
    };
    unsafe { rel_elems(env, pcm, buf, JNI_ABORT) };

    if status != 1 || lang_out[0] == 0 {
        return ptr::null_mut();
    }
    unsafe { c_ptr_to_jstring(env, lang_out.as_ptr() as *const c_char) }
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_com_saadhjawwadh_notebook_voice_TinyAsrNative_nativeFreeLid(
    _env: *mut JNIEnv,
    _cls: jclass,
    lid_ptr: jlong,
) {
    if lid_ptr != 0 {
        unsafe { ea_tinylid_free(lid_ptr as *mut c_void) };
    }
}
