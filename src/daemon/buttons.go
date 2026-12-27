package main

/*
#cgo CFLAGS: -fobjc-arc
#cgo LDFLAGS: -framework Foundation -framework CoreFoundation -framework AudioToolbox -framework UserNotifications
#include <stdlib.h>
#include "buttons.h"
*/
import "C"

import (
	"runtime"
	"sync"
	"time"
	"unsafe"
)

func init() { runtime.LockOSThread() } // main() stays on the main thread

// mainLoop runs the main thread's event loop. iOS reports volume changes there.
func mainLoop() { C.pg_main() }

// The service listens to the volume buttons itself, so nothing is injected into
// the home screen or into apps. Only the button hardware is matched: touches
// and typing are never delivered here.

var presses struct {
	sync.Mutex
	up    bool
	n     int
	first time.Time
	t     *time.Timer
	fire  func(up bool)
	limit func() time.Duration
}

//export goButton
func goButton(usage C.int) {
	p := &presses
	p.Lock()
	defer p.Unlock()
	up, pending := usage == 0xE9, p.t != nil && p.t.Stop()
	switch {
	case usage != 0xE9 && usage != 0xEA: // side button etc.: part of another gesture
		p.n = -100
	case !pending || p.n == 0:
		p.n, p.up, p.first = 1, up, time.Now()
	case p.n > 0 && p.up == up:
		p.n++
	default:
		p.n = -100
	}
	w := 450 * time.Millisecond
	if p.limit != nil {
		w = p.limit()
	}
	// decide only once the presses have stopped, so holding or tapping the
	// button many times just changes the volume
	p.t = time.AfterFunc(w, func() {
		p.Lock()
		n, u, f := p.n, p.up, p.fire
		p.n = 0
		p.Unlock()
		if n == 2 && f != nil {
			f(u)
		}
	})
}

func buttonsStart(e *engine) {
	presses.Lock()
	presses.fire = e.shortcut
	presses.limit = func() time.Duration {
		if e.mu.TryLock() {
			defer e.mu.Unlock()
			lastLimit = time.Duration(e.st.Set.PressMs) * time.Millisecond
		}
		return lastLimit
	}
	presses.Unlock()
	buttonsListen(e.st.Set.buttons())
}

var lastLimit = 450 * time.Millisecond

func buttonsListen(on bool) {
	v := C.int(0)
	if on {
		v = 1
	}
	C.pg_buttons(v)
}

func buttonDevices() int { return int(C.pg_button_devices()) }

// volumeRestore puts the volume back to what it was before the first press.
func volumeRestore() {
	presses.Lock()
	ago := time.Since(presses.first).Seconds() + 0.03
	presses.Unlock()
	C.pg_volume_restore(C.double(ago))
}

func buzz(ok bool) {
	v := C.int(0)
	if ok {
		v = 1
	}
	C.pg_buzz(v)
}

func banner(title, text string) {
	a, b := C.CString(title), C.CString(text)
	defer C.free(unsafe.Pointer(a))
	defer C.free(unsafe.Pointer(b))
	C.pg_banner(a, b)
}
