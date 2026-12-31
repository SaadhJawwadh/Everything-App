extern crate tinyasr;

#[cfg(target_os = "android")]
mod jni;

use std::ffi::{CStr, c_char, c_void};
use std::fs;
use std::thread;

type ClockFn = Option<extern "C" fn() -> f64>;

unsafe extern "C" {
    fn tinyasr_version() -> u32;
    fn tinyasr_load(
        asr: *const u8,
        asr_len: usize,
        vad: *const u8,
        vad_len: usize,
        err: *mut c_char,
        err_len: usize,
    ) -> *mut c_void;
    fn tinyasr_load_file(
        asr_path: *const c_char,
        vad_path: *const c_char,
        err: *mut c_char,
        err_len: usize,
    ) -> *mut c_void;
    fn tinyasr_set_para(
        m: *mut c_void,
        para: *const u8,
        para_len: usize,
        err: *mut c_char,
        err_len: usize,
    ) -> i32;
    fn tinyasr_set_para_file(
        m: *mut c_void,
        para_path: *const c_char,
        err: *mut c_char,
        err_len: usize,
    ) -> i32;
    fn tinyasr_free(m: *mut c_void);
    fn tinyasr_set_threads(m: *mut c_void, threads: u32);
    fn tinyasr_chunk_ms(m: *const c_void) -> u32;
    fn tinyasr_lang_count(m: *const c_void) -> u32;
    fn tinyasr_lang(m: *const c_void, i: u32) -> *const c_char;
    fn tinyasr_session_new(
        m: *const c_void,
        lang: *const c_char,
        clock: ClockFn,
        beam: u32,
        low_cpu: i32,
        err: *mut c_char,
        err_len: usize,
    ) -> *mut c_void;
    fn tinyasr_session_push(s: *mut c_void, pcm: *const f32, n: usize) -> *const c_char;
    fn tinyasr_session_finish(s: *mut c_void) -> *const c_char;
    fn tinyasr_session_lang(s: *const c_void) -> *const c_char;
    fn tinyasr_session_set_context(
        s: *mut c_void,
        title: *const c_char,
        description: *const c_char,
        caption: *const c_char,
        score: f32,
    );
    fn tinyasr_session_free(s: *mut c_void);

    fn tinylid_load(data: *const u8, len: usize) -> *mut c_void;
    fn tinylid_free(h: *mut c_void);
    fn tinylid_set_threads(h: *mut c_void, threads: u32);
    fn tinylid_set_vad(h: *mut c_void, data: *const u8, len: usize) -> i32;
    fn tinylid_detect(
        h: *const c_void,
        audio: *const f32,
        n: usize,
        candidates: *const c_char,
        lang_out: *mut c_char,
        lang_len: usize,
        p_out: *mut f32,
    ) -> i32;
}

/// Returns recommended worker thread count (1..=4) based on fast core capacity on
/// Linux/Android or available parallelism elsewhere.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_pin_big_cores() -> i32 {
    let mut capacities = Vec::new();
    let mut max_cap: u32 = 0;

    for cpu_index in 0..32u32 {
        let path = format!("/sys/devices/system/cpu/cpu{cpu_index}/cpu_capacity");
        let Ok(raw) = fs::read_to_string(&path) else {
            break;
        };
        let cap = raw.trim().parse::<u32>().unwrap_or(0);
        if cap > max_cap {
            max_cap = cap;
        }
        capacities.push(cap);
    }

    if max_cap > 0 {
        let big_count = capacities
            .iter()
            .filter(|&&c| c.saturating_mul(10) >= max_cap.saturating_mul(9))
            .count();
        if big_count > 0 {
            return big_count.clamp(1, 4) as i32;
        }
    }

    thread::available_parallelism()
        .map(|n| (n.get() / 2).clamp(1, 4) as i32)
        .unwrap_or(2)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_version() -> u32 {
    unsafe { tinyasr_version() }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_load(
    asr: *const u8,
    asr_len: usize,
    vad: *const u8,
    vad_len: usize,
    err: *mut c_char,
    err_len: usize,
) -> *mut c_void {
    unsafe { tinyasr_load(asr, asr_len, vad, vad_len, err, err_len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_load_file(
    asr_path: *const c_char,
    vad_path: *const c_char,
    err: *mut c_char,
    err_len: usize,
) -> *mut c_void {
    unsafe { tinyasr_load_file(asr_path, vad_path, err, err_len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_set_para(
    m: *mut c_void,
    para: *const u8,
    para_len: usize,
    err: *mut c_char,
    err_len: usize,
) -> i32 {
    unsafe { tinyasr_set_para(m, para, para_len, err, err_len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_set_para_file(
    m: *mut c_void,
    para_path: *const c_char,
    err: *mut c_char,
    err_len: usize,
) -> i32 {
    unsafe { tinyasr_set_para_file(m, para_path, err, err_len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_free(m: *mut c_void) {
    unsafe { tinyasr_free(m) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_set_threads(m: *mut c_void, threads: u32) {
    unsafe { tinyasr_set_threads(m, threads) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_chunk_ms(m: *const c_void) -> u32 {
    unsafe { tinyasr_chunk_ms(m) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_lang_count(m: *const c_void) -> u32 {
    unsafe { tinyasr_lang_count(m) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_lang(m: *const c_void, i: u32) -> *const c_char {
    unsafe { tinyasr_lang(m, i) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_new(
    m: *const c_void,
    lang: *const c_char,
    clock: ClockFn,
    beam: u32,
    low_cpu: i32,
    err: *mut c_char,
    err_len: usize,
) -> *mut c_void {
    unsafe { tinyasr_session_new(m, lang, clock, beam, low_cpu, err, err_len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_push(
    s: *mut c_void,
    pcm: *const f32,
    n: usize,
) -> *const c_char {
    unsafe { tinyasr_session_push(s, pcm, n) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_finish(s: *mut c_void) -> *const c_char {
    unsafe { tinyasr_session_finish(s) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_lang(s: *const c_void) -> *const c_char {
    unsafe { tinyasr_session_lang(s) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_set_context(
    s: *mut c_void,
    title: *const c_char,
    description: *const c_char,
    caption: *const c_char,
    score: f32,
) {
    unsafe { tinyasr_session_set_context(s, title, description, caption, score) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinyasr_session_free(s: *mut c_void) {
    unsafe { tinyasr_session_free(s) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_load(data: *const u8, len: usize) -> *mut c_void {
    unsafe { tinylid_load(data, len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_load_file(path: *const c_char) -> *mut c_void {
    if path.is_null() {
        return std::ptr::null_mut();
    }
    let Ok(path_str) = unsafe { CStr::from_ptr(path) }.to_str() else {
        return std::ptr::null_mut();
    };
    let Ok(bytes) = fs::read(path_str) else {
        return std::ptr::null_mut();
    };
    unsafe { tinylid_load(bytes.as_ptr(), bytes.len()) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_free(h: *mut c_void) {
    unsafe { tinylid_free(h) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_set_threads(h: *mut c_void, threads: u32) {
    unsafe { tinylid_set_threads(h, threads) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_set_vad(h: *mut c_void, data: *const u8, len: usize) -> i32 {
    unsafe { tinylid_set_vad(h, data, len) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_set_vad_file(
    h: *mut c_void,
    vad_path: *const c_char,
) -> i32 {
    if h.is_null() || vad_path.is_null() {
        return -1;
    }
    let Ok(path_str) = unsafe { CStr::from_ptr(vad_path) }.to_str() else {
        return -1;
    };
    let Ok(bytes) = fs::read(path_str) else {
        return -1;
    };
    unsafe { tinylid_set_vad(h, bytes.as_ptr(), bytes.len()) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ea_tinylid_detect(
    h: *const c_void,
    audio: *const f32,
    n: usize,
    candidates: *const c_char,
    lang_out: *mut c_char,
    lang_len: usize,
    p_out: *mut f32,
) -> i32 {
    unsafe { tinylid_detect(h, audio, n, candidates, lang_out, lang_len, p_out) }
}
