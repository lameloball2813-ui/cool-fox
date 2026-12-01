//! Cutscene frame generation (Pelican): while nobody touches the keyboard, mouse or a controller for a few seconds,
//! as in a cutscene, frame generation shows the most frames (`VICTORY_IDLE_FRAMEGEN`, 6 unless set; 0 turns this
//! off); the first key, mouse movement or button goes back to the F1 menu's count at once. The latency frame
//! generation adds does not matter while nothing is being pressed. `VICTORY_IDLE_FRAMEGEN_S`: seconds idle first (4).
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, Ordering::Relaxed};
use std::sync::OnceLock;
use windows_sys::Win32::System::SystemInformation::GetTickCount64;
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{GetLastInputInfo, LASTINPUTINFO};
use windows_sys::Win32::UI::Input::XboxController::{XInputGetState, XINPUT_STATE};

fn env_u32(name: &str, default: u32) -> u32 {
    std::env::var(name).ok().and_then(|v| v.trim().parse().ok()).unwrap_or(default)
}

pub(crate) fn times() -> u32 {
    static T: OnceLock<u32> = OnceLock::new();
    *T.get_or_init(|| match env_u32("VICTORY_IDLE_FRAMEGEN", 6) { 0 => 0, n => n.clamp(2, 6) })
}

fn idle_ms() -> u64 {
    static S: OnceLock<u64> = OnceLock::new();
    *S.get_or_init(|| u64::from(env_u32("VICTORY_IDLE_FRAMEGEN_S", 4).max(1)) * 1000)
}

static LAST_PAD_MS: AtomicU64 = AtomicU64::new(0);
static PACKETS: [AtomicU32; 4] = [const { AtomicU32::new(u32::MAX) }; 4];
static LAST_CHECK_MS: AtomicU64 = AtomicU64::new(0);
static WAS_IDLE: AtomicBool = AtomicBool::new(false);
static IDLE: AtomicBool = AtomicBool::new(false);

/// Whether no input came for the idle time (checked at most every 50 ms).
pub(crate) fn idle() -> bool {
    if times() == 0 {
        return false;
    }
    // SAFETY: plain system queries into locals.
    let now = unsafe { GetTickCount64() };
    if now.saturating_sub(LAST_CHECK_MS.load(Relaxed)) < 50 {
        return IDLE.load(Relaxed);
    }
    LAST_CHECK_MS.store(now, Relaxed);
    for (pad, seen) in PACKETS.iter().enumerate() {
        let mut state: XINPUT_STATE = unsafe { std::mem::zeroed() };
        // SAFETY: as above.
        if unsafe { XInputGetState(pad as u32, &mut state) } == 0 {
            let g = state.Gamepad;
            let moved = g.wButtons != 0
                || g.bLeftTrigger > 30
                || g.bRightTrigger > 30
                || [g.sThumbLX, g.sThumbLY, g.sThumbRX, g.sThumbRY].iter().any(|v| v.unsigned_abs() > 8000);
            if seen.swap(state.dwPacketNumber, Relaxed) != state.dwPacketNumber && moved {
                LAST_PAD_MS.store(now, Relaxed);
            }
        }
    }
    let mut info = LASTINPUTINFO { cbSize: size_of::<LASTINPUTINFO>() as u32, dwTime: 0 };
    // SAFETY: as above.
    let keys_ms = if unsafe { GetLastInputInfo(&mut info) } != 0 {
        // dwTime is the low 32 bits of the tick count.
        u64::from((now as u32).wrapping_sub(info.dwTime))
    } else {
        0
    };
    let pad_ms = now.saturating_sub(LAST_PAD_MS.load(Relaxed));
    let idle = keys_ms >= idle_ms() && pad_ms >= idle_ms();
    IDLE.store(idle, Relaxed);
    if WAS_IDLE.swap(idle, Relaxed) != idle {
        tracing::info!(idle, times = times(), "cutscene frame generation: {}", if idle { "no input, the most frames" } else { "input again, the menu's count" });
    }
    idle
}
