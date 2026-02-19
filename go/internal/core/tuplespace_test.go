package core

import (
	"testing"
	"time"
)

func TestTupleSpaceOperations(t *testing.T) {
	ts := NewTupleSpace()

	ts.WR("k", "v1")
	ts.WR("k", "v2")
	if got := ts.RD("k"); got != "v1" {
		t.Fatalf("RD expected v1, got %q", got)
	}
	if got := ts.IN("k"); got != "v1" {
		t.Fatalf("IN expected v1, got %q", got)
	}
	if got := ts.IN("k"); got != "v2" {
		t.Fatalf("IN expected v2, got %q", got)
	}

	blocked := make(chan string, 1)
	go func() {
		blocked <- ts.RD("wait")
	}()

	select {
	case <-blocked:
		t.Fatalf("RD should block when key is missing")
	case <-time.After(100 * time.Millisecond):
	}

	ts.WR("wait", "ok")
	select {
	case got := <-blocked:
		if got != "ok" {
			t.Fatalf("RD expected ok, got %q", got)
		}
	case <-time.After(time.Second):
		t.Fatalf("RD did not unblock")
	}

	ts.WR("in1", "abc")
	if !ts.EX("in1", "out1", 1) {
		t.Fatalf("EX with service 1 should succeed")
	}
	if got := ts.RD("out1"); got != "ABC" {
		t.Fatalf("EX service 1 expected ABC, got %q", got)
	}

	ts.WR("in2", "xyz")
	if ts.EX("in2", "out2", 99) {
		t.Fatalf("EX with missing service should fail")
	}
}
