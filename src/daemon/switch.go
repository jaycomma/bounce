package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"math/rand"
	"net/url"
	"slices"
	"strings"
	"sync"
	"time"
)

// note adds a line to the activity log shown in the app.
func (e *engine) note(f string, a ...any) {
	e.logMu.Lock()
	defer e.logMu.Unlock()
	e.log = append(e.log, time.Now().Format("Jan 2 15:04:05")+"  "+fmt.Sprintf(f, a...))
	if len(e.log) > 300 {
		e.log = e.log[len(e.log)-300:]
	}
}

// pool is the proxies the switch buttons choose from.
func (e *engine) pool(g *group) []string {
	var all, fav []string
	for _, p := range g.Proxies {
		all = append(all, p.Tag)
		if slices.Contains(e.st.Favs[g.ID], p.Tag) {
			fav = append(fav, p.Tag)
		}
	}
	if e.st.Set.FavOnly && len(fav) > 0 {
		return fav
	}
	return all
}

// step switches to the next, previous, a random or the fastest proxy.
func (e *engine) step(mode, why string) error {
	if !e.stepping.TryLock() {
		return errors.New("already switching")
	}
	defer e.stepping.Unlock()
	e.mu.Lock()
	e.syncSelected()
	g, sel, err := e.current()
	if err != nil {
		e.mu.Unlock()
		return err
	}
	pool, recent := e.pool(g), slices.Clone(e.st.Recent[g.ID])
	e.mu.Unlock()
	if len(pool) == 1 && pool[0] == sel {
		return errors.New("there is only one proxy to choose from")
	}
	i, tag := slices.Index(pool, sel), ""
	switch mode {
	case "next":
		tag = pool[(i+1)%len(pool)]
	case "previous":
		if i < 0 {
			i = 0
		}
		tag = pool[(i-1+len(pool))%len(pool)]
	case "random":
		tag = pickRandom(pool, recent, sel, 1)[0]
	case "fastest":
		if e.live.Load() != "protected" {
			return errors.New("turn protection on first")
		}
		best := 0
		for t, ms := range e.testMany(pickRandom(pool, recent, sel, 10), 10) {
			if ms > 0 && (tag == "" || ms < best) {
				tag, best = t, ms
			}
		}
		if tag == "" {
			return errors.New("none of the 10 proxies tested answered")
		}
	default:
		return errors.New("unknown action")
	}
	return e.selectProxy(tag, why)
}

// pickRandom returns up to n different proxies, leaving out the current one and
// the most recently used ones as long as enough others are left.
func pickRandom(pool, recent []string, sel string, n int) []string {
	skip := map[string]bool{sel: true}
	for i := len(recent) - 1; i >= 0 && len(skip) < len(pool)/2 && len(skip) < 25; i-- {
		skip[recent[i]] = true
	}
	var c []string
	for _, t := range pool {
		if !skip[t] {
			c = append(c, t)
		}
	}
	if len(c) == 0 {
		c = slices.Clone(pool)
	}
	rand.Shuffle(len(c), func(i, j int) { c[i], c[j] = c[j], c[i] })
	return c[:min(n, len(c))]
}

// test measures one proxy without switching to it. 0 means no answer.
func (e *engine) test(tag string) int {
	e.mu.Lock()
	s := e.st.Set
	e.mu.Unlock()
	b, code, err := e.clashT(time.Duration(s.TestMs+3000)*time.Millisecond, "GET",
		fmt.Sprintf("/proxies/%s/delay?timeout=%d&url=%s", url.PathEscape(tag), s.TestMs, url.QueryEscape(s.TestURL)), nil)
	var v struct{ Delay int }
	if err != nil || code != 200 || json.Unmarshal(b, &v) != nil {
		v.Delay = 0
	}
	e.logMu.Lock()
	if v.Delay > 0 {
		e.delays[tag] = v.Delay
	} else {
		e.delays[tag] = -1
	}
	e.logMu.Unlock()
	return v.Delay
}

func (e *engine) testMany(tags []string, parallel int) map[string]int {
	out, mu, wg, sem := map[string]int{}, sync.Mutex{}, sync.WaitGroup{}, make(chan struct{}, parallel)
	gen := e.testGen.Load()
	for _, t := range tags {
		sem <- struct{}{}
		if e.testGen.Load() != gen || e.live.Load() != "protected" { // cancelled
			<-sem
			break
		}
		wg.Add(1)
		go func() {
			defer func() { <-sem; wg.Done() }()
			ms := e.test(t)
			mu.Lock()
			out[t] = ms
			mu.Unlock()
		}()
	}
	wg.Wait()
	return out
}

// auto runs the timed switch and the replacement of dead proxies.
func (e *engine) auto() {
	var checked time.Time
	for {
		time.Sleep(3 * time.Second)
		if e.live.Load() != "protected" {
			checked = time.Now()
			continue
		}
		e.mu.Lock()
		s, last, tag := e.st.Set, e.switched, ""
		if _, sel, err := e.current(); err == nil {
			tag = sel
		}
		e.mu.Unlock()
		if s.RotateMin > 0 && time.Since(last) >= time.Duration(s.RotateMin)*time.Minute {
			if err := e.step(s.RotateMode, "timer"); err != nil {
				e.note("Timed switch failed: %v", err)
				time.Sleep(20 * time.Second)
			}
			continue
		}
		if !s.Failover || time.Since(checked) < 30*time.Second {
			continue
		}
		checked = time.Now()
		if e.test(tag) > 0 || e.test(tag) > 0 || primaryAddr() == "" {
			continue
		}
		e.replaceDead(tag)
		checked = time.Now()
	}
}

func (e *engine) replaceDead(tag string) {
	e.mu.Lock()
	g, sel, err := e.current()
	if err != nil || sel != tag { // switched by hand meanwhile
		e.mu.Unlock()
		return
	}
	c := pickRandom(e.pool(g), e.st.Recent[g.ID], sel, 6)
	e.mu.Unlock()
	for t, ms := range e.testMany(c, 3) {
		if ms > 0 {
			if e.selectProxy(t, tag+" stopped answering") == nil {
				return
			}
		}
	}
	e.note("%s stopped answering, and so did %d others. Keeping it.", tag, len(c))
}

// shortcut is called when a volume button was pressed exactly twice.
func (e *engine) shortcut(up bool) {
	e.mu.Lock()
	s := e.st.Set
	e.mu.Unlock()
	mode, name := s.VolUp, "volume up"
	if !up {
		mode, name = s.VolDown, "volume down"
	}
	if mode == "off" || e.live.Load() != "protected" {
		return
	}
	if s.KeepVolume {
		volumeRestore()
	}
	if err := e.step(mode, name+" twice"); err != nil {
		e.note("Shortcut failed: %v", err)
		if s.Buzz {
			buzz(false)
		}
		if s.Banner {
			banner("Couldn't switch", strings.ToUpper(err.Error()[:1])+err.Error()[1:])
		}
		return
	}
	if s.Buzz {
		buzz(true)
	}
	if s.Banner {
		e.mu.Lock()
		_, tag, _ := e.current()
		e.mu.Unlock()
		if ip, city, err := e.lookIP(); err == nil {
			banner(tag, strings.TrimSpace(city+"  "+ip))
		} else {
			banner(tag, "This proxy isn't answering.")
		}
	}
}
