package main

// Thin Win32 bindings using only the standard library (no cgo, no modules).

import (
	"os"
	"strings"
	"syscall"
	"unsafe"
)

var (
	user32   = syscall.NewLazyDLL("user32.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")
	shell32  = syscall.NewLazyDLL("shell32.dll")
	advapi32 = syscall.NewLazyDLL("advapi32.dll")

	pGetMessageTime   = user32.NewProc("GetMessageTime")
	pPostMessageW     = user32.NewProc("PostMessageW")
	pGetAsyncKeyState = user32.NewProc("GetAsyncKeyState")
	pLoadImageW       = user32.NewProc("LoadImageW")
	pGetSystemMetrics = user32.NewProc("GetSystemMetrics")
	pShowWindow       = user32.NewProc("ShowWindow")
	pIsIconic         = user32.NewProc("IsIconic")
	pFindWindowW      = user32.NewProc("FindWindowW")
	pEnumWindows      = user32.NewProc("EnumWindows")
	pIsWindowVisible  = user32.NewProc("IsWindowVisible")

	pRegisterClassExW          = user32.NewProc("RegisterClassExW")
	pCreateWindowExW           = user32.NewProc("CreateWindowExW")
	pDefWindowProcW            = user32.NewProc("DefWindowProcW")
	pGetMessageW               = user32.NewProc("GetMessageW")
	pTranslateMessage          = user32.NewProc("TranslateMessage")
	pDispatchMessageW          = user32.NewProc("DispatchMessageW")
	pPostQuitMessage           = user32.NewProc("PostQuitMessage")
	pRegisterRawInputDevices   = user32.NewProc("RegisterRawInputDevices")
	pGetRawInputData           = user32.NewProc("GetRawInputData")
	pGetRawInputDeviceInfoW    = user32.NewProc("GetRawInputDeviceInfoW")
	pSetWindowsHookExW         = user32.NewProc("SetWindowsHookExW")
	pCallNextHookEx            = user32.NewProc("CallNextHookEx")
	pUnhookWindowsHookEx       = user32.NewProc("UnhookWindowsHookEx")
	pSendInput                 = user32.NewProc("SendInput")
	pGetForegroundWindow       = user32.NewProc("GetForegroundWindow")
	pGetWindowThreadProcessId  = user32.NewProc("GetWindowThreadProcessId")
	pGetWindowTextW            = user32.NewProc("GetWindowTextW")
	pSetTimer                  = user32.NewProc("SetTimer")
	pKillTimer                 = user32.NewProc("KillTimer")
	pLoadIconW                 = user32.NewProc("LoadIconW")
	pCreatePopupMenu           = user32.NewProc("CreatePopupMenu")
	pAppendMenuW               = user32.NewProc("AppendMenuW")
	pTrackPopupMenu            = user32.NewProc("TrackPopupMenu")
	pDestroyMenu               = user32.NewProc("DestroyMenu")
	pGetCursorPos              = user32.NewProc("GetCursorPos")
	pSetForegroundWindow       = user32.NewProc("SetForegroundWindow")
	pRegisterWindowMessageW    = user32.NewProc("RegisterWindowMessageW")
	pMessageBoxW               = user32.NewProc("MessageBoxW")
	pShellNotifyIconW          = shell32.NewProc("Shell_NotifyIconW")
	pShellExecuteW             = shell32.NewProc("ShellExecuteW")
	pGetModuleHandleW          = kernel32.NewProc("GetModuleHandleW")
	pSetStdHandle              = kernel32.NewProc("SetStdHandle")
	pOpenProcess               = kernel32.NewProc("OpenProcess")
	pCloseHandle               = kernel32.NewProc("CloseHandle")
	pQueryFullProcessImageName = kernel32.NewProc("QueryFullProcessImageNameW")
	pCreateMutexW              = kernel32.NewProc("CreateMutexW")
	pGetTickCount64            = kernel32.NewProc("GetTickCount64")
	pRegSetKeyValueW           = advapi32.NewProc("RegSetKeyValueW")
	pRegDeleteKeyValueW        = advapi32.NewProc("RegDeleteKeyValueW")
	pRegGetValueW              = advapi32.NewProc("RegGetValueW")
)

const (
	wmDestroy         = 0x0002
	wmEndSession      = 0x0016
	wmTimer           = 0x0113
	wmInput           = 0x00FF
	wmApp             = 0x8000
	wmTray            = wmApp + 1
	wmUICall          = wmApp + 2 // the settings page has work queued for this thread
	wmShowUI          = wmApp + 3 // a second launch asks the running app to show settings
	wmKnobKey         = wmApp + 4 // the hook saw the knob's F13; wParam indexes gestureNames
	wmBrightnessShown = wmApp + 5 // a screen took a brightness change; wParam = level, lParam = HMONITOR
	vkF13             = 0x7C
	wmLButtonUp       = 0x0202
	wmRButtonUp       = 0x0205
	wmKeyDown         = 0x0100
	wmSysKeyDown      = 0x0104
	whKeyboardLL      = 13
	ridInput          = 0x10000003
	ridiDeviceName    = 0x20000007
	ridevInputSink    = 0x00000100
	rimTypeHID        = 2

	inputMouse    = 0
	inputKeyboard = 1
	keyUp         = 0x0002
	keyExtended   = 0x0001
	mouseWheel    = 0x0800
	mouseHWheel   = 0x1000

	nimAdd     = 0
	nimModify  = 1
	nimDelete  = 2
	nifMessage = 1
	nifIcon    = 2
	nifTip     = 4
	nifInfo    = 0x10

	mfString    = 0x0000
	mfGrayed    = 0x0001
	mfChecked   = 0x0008
	mfSeparator = 0x0800

	tpmRightButton = 0x0002
	tpmReturnCmd   = 0x0100

	hkeyCurrentUser = 0x80000001
	regSZ           = 1
	rrfRtRegSZ      = 0x00000002

	processQueryLimited = 0x1000
	errorAlreadyExists  = 183
)

type wndClassEx struct {
	Size       uint32
	Style      uint32
	WndProc    uintptr
	ClsExtra   int32
	WndExtra   int32
	Instance   uintptr
	Icon       uintptr
	Cursor     uintptr
	Background uintptr
	MenuName   *uint16
	ClassName  *uint16
	IconSm     uintptr
}

type point struct{ X, Y int32 }

type msg struct {
	Hwnd    uintptr
	Message uint32
	WParam  uintptr
	LParam  uintptr
	Time    uint32
	Pt      point
	Private uint32
}

type rawInputDevice struct {
	UsagePage uint16
	Usage     uint16
	Flags     uint32
	Target    uintptr
}

type rawInputHeader struct {
	Type   uint32
	Size   uint32
	Device uintptr
	WParam uintptr
}

type kbdLLHook struct {
	VkCode    uint32
	ScanCode  uint32
	Flags     uint32
	Time      uint32
	ExtraInfo uintptr
}

// ownInputMark is stored in dwExtraInfo of every key this app sends, so the
// keyboard hook can tell its own keys from anyone else's.
const ownInputMark uintptr = 0x414B4E42 // "AKNB"

// INPUT is 40 bytes on amd64; both variants are laid out explicitly.
type keyInput struct {
	Type  uint32
	_     uint32
	Vk    uint16
	Scan  uint16
	Flags uint32
	Time  uint32
	_     uint32
	Extra uintptr
	_     [8]byte
}

type mouseInput struct {
	Type      uint32
	_         uint32
	Dx        int32
	Dy        int32
	MouseData uint32
	Flags     uint32
	Time      uint32
	_         uint32
	Extra     uintptr
}

type notifyIconData struct {
	Size            uint32
	Hwnd            uintptr
	ID              uint32
	Flags           uint32
	CallbackMessage uint32
	Icon            uintptr
	Tip             [128]uint16
	State           uint32
	StateMask       uint32
	Info            [256]uint16
	Version         uint32
	InfoTitle       [64]uint16
	InfoFlags       uint32
	GUID            [16]byte
	BalloonIcon     uintptr
}

func u16(s string) *uint16 {
	p, _ := syscall.UTF16PtrFromString(s)
	return p
}

func copyU16(dst []uint16, s string) {
	src, _ := syscall.UTF16FromString(s)
	if len(src) > len(dst) {
		src = src[:len(dst)]
		src[len(src)-1] = 0
	}
	copy(dst, src)
}

func tickMs() uint64 {
	r, _, _ := pGetTickCount64.Call()
	return uint64(r)
}

func messageBox(title, text string) {
	pMessageBoxW.Call(0, uintptr(unsafe.Pointer(u16(text))), uintptr(unsafe.Pointer(u16(title))), 0x40)
}

// foregroundApp returns the exe file name and window title of the active window.
func foregroundApp() (exe, title string) {
	hwnd, _, _ := pGetForegroundWindow.Call()
	if hwnd == 0 {
		return "", ""
	}
	return windowApp(hwnd)
}

// windowApp returns the exe file name and title of a top-level window. Store
// (UWP) apps all live in ApplicationFrameHost.exe windows; for those it
// returns the app's own process, found as a child window from another process,
// so each app gets its own profile and light colour.
func windowApp(hwnd uintptr) (exe, title string) {
	exe, title = windowProcess(hwnd)
	if strings.EqualFold(exe, "ApplicationFrameHost.exe") {
		if child := uwpContent(hwnd); child != 0 {
			if real, _ := windowProcess(child); real != "" {
				exe = real
			}
		}
	}
	return exe, title
}

var (
	pEnumChildWindows = user32.NewProc("EnumChildWindows")
	uwpFramePID       uint32
	uwpFound          uintptr
	uwpEnumCallback   = syscall.NewCallback(func(child, _ uintptr) uintptr {
		var pid uint32
		pGetWindowThreadProcessId.Call(child, uintptr(unsafe.Pointer(&pid)))
		if pid != 0 && pid != uwpFramePID {
			uwpFound = child
			return 0
		}
		return 1
	})
)

// uwpContent returns the child window of a frame host window that belongs to
// the hosted app, or 0. Main thread only.
func uwpContent(frame uintptr) uintptr {
	uwpFramePID, uwpFound = 0, 0
	pGetWindowThreadProcessId.Call(frame, uintptr(unsafe.Pointer(&uwpFramePID)))
	pEnumChildWindows.Call(frame, uwpEnumCallback, 0)
	return uwpFound
}

func windowProcess(hwnd uintptr) (exe, title string) {
	tbuf := make([]uint16, 512)
	n, _, _ := pGetWindowTextW.Call(hwnd, uintptr(unsafe.Pointer(&tbuf[0])), uintptr(len(tbuf)))
	title = syscall.UTF16ToString(tbuf[:n])

	var pid uint32
	pGetWindowThreadProcessId.Call(hwnd, uintptr(unsafe.Pointer(&pid)))
	if pid == 0 {
		return "", title
	}
	h, _, _ := pOpenProcess.Call(processQueryLimited, 0, uintptr(pid))
	if h == 0 {
		return "", title
	}
	defer pCloseHandle.Call(h)
	pbuf := make([]uint16, 1024)
	size := uint32(len(pbuf))
	ok, _, _ := pQueryFullProcessImageName.Call(h, 0, uintptr(unsafe.Pointer(&pbuf[0])), uintptr(unsafe.Pointer(&size)))
	if ok == 0 {
		return "", title
	}
	full := syscall.UTF16ToString(pbuf[:size])
	for i := len(full) - 1; i >= 0; i-- {
		if full[i] == '\\' || full[i] == '/' {
			return full[i+1:], title
		}
	}
	return full, title
}

func rawDeviceName(device uintptr) string {
	var size uint32
	pGetRawInputDeviceInfoW.Call(device, ridiDeviceName, 0, uintptr(unsafe.Pointer(&size)))
	if size == 0 || size > 4096 {
		return ""
	}
	buf := make([]uint16, size+1)
	pGetRawInputDeviceInfoW.Call(device, ridiDeviceName, uintptr(unsafe.Pointer(&buf[0])), uintptr(unsafe.Pointer(&size)))
	return syscall.UTF16ToString(buf)
}

func sendKey(vk uint16, up bool) {
	in := keyInput{Type: inputKeyboard, Vk: vk, Extra: ownInputMark}
	if extendedKeys[vk] {
		in.Flags |= keyExtended
	}
	if up {
		in.Flags |= keyUp
	}
	pSendInput.Call(1, uintptr(unsafe.Pointer(&in)), unsafe.Sizeof(in))
}

func sendWheel(horizontal bool, notches int) {
	in := mouseInput{Type: inputMouse, MouseData: uint32(int32(notches * 120)), Flags: mouseWheel}
	if horizontal {
		in.Flags = mouseHWheel
	}
	pSendInput.Call(1, uintptr(unsafe.Pointer(&in)), unsafe.Sizeof(in))
}

func sendMouseButton(downFlag, upFlag uint32) {
	for _, f := range []uint32{downFlag, upFlag} {
		in := mouseInput{Type: inputMouse, Flags: f}
		pSendInput.Call(1, uintptr(unsafe.Pointer(&in)), unsafe.Sizeof(in))
	}
}

const runKey = `Software\Microsoft\Windows\CurrentVersion\Run`
const runValue = "AnticaterKnob"

// autostartValue returns the command stored under the Run key, or "" when
// there is none.
func autostartValue() string {
	var size uint32
	key, name := u16(runKey), u16(runValue)
	r, _, _ := pRegGetValueW.Call(hkeyCurrentUser, uintptr(unsafe.Pointer(key)),
		uintptr(unsafe.Pointer(name)), rrfRtRegSZ, 0, 0, uintptr(unsafe.Pointer(&size)))
	if r != 0 || size < 2 {
		return ""
	}
	buf := make([]uint16, size/2+1)
	size = uint32(len(buf) * 2)
	r, _, _ = pRegGetValueW.Call(hkeyCurrentUser, uintptr(unsafe.Pointer(key)),
		uintptr(unsafe.Pointer(name)), rrfRtRegSZ, 0, uintptr(unsafe.Pointer(&buf[0])), uintptr(unsafe.Pointer(&size)))
	if r != 0 {
		return ""
	}
	return syscall.UTF16ToString(buf)
}

// runCommandExe takes the program path out of a Run command line:
// `"C:\a b\x.exe" --flag` gives `C:\a b\x.exe`.
func runCommandExe(cmd string) string {
	cmd = strings.TrimSpace(cmd)
	if strings.HasPrefix(cmd, `"`) {
		if end := strings.Index(cmd[1:], `"`); end >= 0 {
			return cmd[1 : 1+end]
		}
		return cmd[1:]
	}
	// Unquoted: Windows also accepts `C:\Program Files\x.exe --flag`, so cut
	// after the first ".exe" that ends a word rather than at the first space.
	// Compare byte by byte against the ASCII ".exe" so offsets stay valid for
	// any UTF-8 path (strings.ToLower can change byte lengths).
	for i := 0; i+4 <= len(cmd); i++ {
		end := i + 4
		if strings.EqualFold(cmd[i:end], ".exe") && (end == len(cmd) || cmd[end] == ' ' || cmd[end] == '\t') {
			return cmd[:end]
		}
	}
	if i := strings.IndexAny(cmd, " \t"); i >= 0 {
		return cmd[:i]
	}
	return cmd
}

// samePath compares two Windows paths, ignoring case and slash direction.
func samePath(a, b string) bool {
	norm := func(p string) string { return strings.ToLower(strings.ReplaceAll(strings.TrimSpace(p), "/", `\`)) }
	return a != "" && norm(a) == norm(b)
}

// autostartEnabled reports whether Windows will start THIS copy of the app at
// sign-in. An entry left by a copy in another folder does not count, so the
// menu tick matches what really happens.
func autostartEnabled() bool {
	exe, err := os.Executable()
	if err != nil {
		return false
	}
	return samePath(runCommandExe(autostartValue()), exe)
}

// setAutostart adds or removes the Run entry and reports a failure in a balloon.
func setAutostart(on bool, exePath string) {
	key, name := u16(runKey), u16(runValue)
	if !on {
		if r, _, _ := pRegDeleteKeyValueW.Call(hkeyCurrentUser, uintptr(unsafe.Pointer(key)), uintptr(unsafe.Pointer(name))); r != 0 && r != uintptr(syscall.ERROR_FILE_NOT_FOUND) {
			balloon("Anticater Knob", L("Không tắt được khởi động cùng Windows: ", "Could not turn off start with Windows: ")+syscall.Errno(r).Error())
		}
		return
	}
	val, _ := syscall.UTF16FromString(`"` + exePath + `"`)
	if r, _, _ := pRegSetKeyValueW.Call(hkeyCurrentUser, uintptr(unsafe.Pointer(key)), uintptr(unsafe.Pointer(name)),
		regSZ, uintptr(unsafe.Pointer(&val[0])), uintptr(len(val)*2)); r != 0 {
		balloon("Anticater Knob", L("Không bật được khởi động cùng Windows: ", "Could not turn on start with Windows: ")+syscall.Errno(r).Error())
	}
}

// repairAutostart runs at start-up. When the Run entry points to an exe that
// no longer exists (the app folder was moved or renamed), it is pointed at
// this copy, so start with Windows keeps working. An entry that points to
// another copy that still exists is left alone.
func repairAutostart() {
	exe, err := os.Executable()
	if err != nil {
		return
	}
	val := strings.TrimSpace(autostartValue())
	// An unquoted command with spaces is ambiguous (`C:\my.exe dir\x.exe`), so
	// it is never rewritten automatically; the menu can still replace it.
	if !strings.HasPrefix(val, `"`) && strings.ContainsAny(val, " \t") {
		return
	}
	old := runCommandExe(val)
	if old == "" || samePath(old, exe) {
		return
	}
	// Only a file that is really gone counts as stale: on access denied or
	// any other error the entry may belong to a copy that still exists.
	if _, err := os.Stat(old); !os.IsNotExist(err) {
		return
	}
	logf("start with Windows pointed to missing %s; now %s", old, exe)
	setAutostart(true, exe)
}

// appIcon returns the icon for the tray (small) or for windows (large). It is
// read from AnticaterKnob.ico next to the exe when that file exists; the icon is
// not compiled into the exe. Without the file the stock application icon is used.
func appIcon(small bool) uintptr {
	metric := uintptr(11) // SM_CXICON
	if small {
		metric = 49 // SM_CXSMICON
	}
	size, _, _ := pGetSystemMetrics.Call(metric)
	if size == 0 {
		size = 32
	}
	// IMAGE_ICON = 1, LR_LOADFROMFILE = 0x10
	if h, _, _ := pLoadImageW.Call(0, uintptr(unsafe.Pointer(u16(iconPath()))), 1, size, size, 0x10); h != 0 {
		return h
	}
	h, _, _ := pLoadIconW.Call(0, idiApplication)
	return h
}

func iconPath() string {
	return strings.TrimSuffix(configPath(), "knob-config.json") + "AnticaterKnob.ico"
}

func shellOpen(path string) {
	pShellExecuteW.Call(0, uintptr(unsafe.Pointer(u16("open"))), uintptr(unsafe.Pointer(u16(path))), 0, 0, 1)
}

// crashFile stays open for the life of the process: the runtime writes to it
// when the app dies.
var crashFile *os.File

// redirectCrashOutput points the process's standard error at path, so the Go
// runtime's panic and fatal-error reports land in that file instead of being
// lost (a -H=windowsgui build has no console). The runtime looks the handle up
// with GetStdHandle on every write, so SetStdHandle is enough. Files over
// 256 KB are started afresh.
func redirectCrashOutput(path string) {
	if st, err := os.Stat(path); err == nil && st.Size() > 256<<10 {
		os.Remove(path)
	}
	f, err := os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	const stdErrorHandle = ^uintptr(11) // STD_ERROR_HANDLE = (DWORD)-12
	if r, _, _ := pSetStdHandle.Call(stdErrorHandle, f.Fd()); r == 0 {
		f.Close()
		return
	}
	crashFile = f
	os.Stderr = f
}
