package core

import (
	"strconv"
	"strings"
	"sync"
)

type Service func(string) string

type TupleSpace struct {
	mu       sync.Mutex
	cond     *sync.Cond
	tuples   map[string][]string
	services map[int]Service
}

func NewTupleSpace() *TupleSpace {
	ts := &TupleSpace{
		tuples: make(map[string][]string),
		services: map[int]Service{
			1: strings.ToUpper,
			2: func(s string) string {
				runes := []rune(s)
				for i, j := 0, len(runes)-1; i < j; i, j = i+1, j-1 {
					runes[i], runes[j] = runes[j], runes[i]
				}
				return string(runes)
			},
			3: func(s string) string {
				return strconv.Itoa(len([]rune(s)))
			},
		},
	}
	ts.cond = sync.NewCond(&ts.mu)
	return ts
}

func (ts *TupleSpace) WR(key, value string) {
	ts.mu.Lock()
	defer ts.mu.Unlock()
	ts.tuples[key] = append(ts.tuples[key], value)
	ts.cond.Broadcast()
}

func (ts *TupleSpace) RD(key string) string {
	ts.mu.Lock()
	defer ts.mu.Unlock()
	for len(ts.tuples[key]) == 0 {
		ts.cond.Wait()
	}
	return ts.tuples[key][0]
}

func (ts *TupleSpace) IN(key string) string {
	ts.mu.Lock()
	defer ts.mu.Unlock()
	for len(ts.tuples[key]) == 0 {
		ts.cond.Wait()
	}
	v := ts.tuples[key][0]
	ts.tuples[key] = ts.tuples[key][1:]
	return v
}

func (ts *TupleSpace) EX(keyIn, keyOut string, svcID int) bool {
	ts.mu.Lock()
	defer ts.mu.Unlock()
	for len(ts.tuples[keyIn]) == 0 {
		ts.cond.Wait()
	}
	v := ts.tuples[keyIn][0]
	ts.tuples[keyIn] = ts.tuples[keyIn][1:]

	svc, ok := ts.services[svcID]
	if !ok {
		return false
	}
	out := svc(v)
	ts.tuples[keyOut] = append(ts.tuples[keyOut], out)
	ts.cond.Broadcast()
	return true
}
