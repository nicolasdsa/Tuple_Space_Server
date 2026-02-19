package main

import (
	"bufio"
	"fmt"
	"linda-go/internal/core"
	"log"
	"net"
	"os"
	"strconv"
	"strings"
)

func main() {
	port := os.Getenv("LINDA_PORT")
	if port == "" {
		port = "55002"
	}

	ln, err := net.Listen("tcp", ":"+port)
	if err != nil {
		log.Printf("listen error: %v", err)
		os.Exit(1)
	}
	defer ln.Close()

	ts := core.NewTupleSpace()
	for {
		conn, err := ln.Accept()
		if err != nil {
			log.Printf("accept error: %v", err)
			continue
		}
		go handleConn(conn, ts)
	}
}

func handleConn(conn net.Conn, ts *core.TupleSpace) {
	defer conn.Close()

	reader := bufio.NewReader(conn)
	for {
		line, err := reader.ReadString('\n')
		if err != nil {
			return
		}
		line = strings.TrimRight(line, "\r\n")
		resp := handleCommand(ts, line)
		if _, err := fmt.Fprintf(conn, "%s\n", resp); err != nil {
			return
		}
	}
}

func handleCommand(ts *core.TupleSpace, line string) string {
	if strings.HasPrefix(line, "WR ") {
		parts := strings.SplitN(line, " ", 3)
		if len(parts) != 3 || parts[1] == "" || parts[2] == "" {
			return "ERROR"
		}
		ts.WR(parts[1], parts[2])
		return "OK"
	}

	parts := strings.Fields(line)
	if len(parts) == 0 {
		return "ERROR"
	}

	switch parts[0] {
	case "RD":
		if len(parts) != 2 {
			return "ERROR"
		}
		return "OK " + ts.RD(parts[1])
	case "IN":
		if len(parts) != 2 {
			return "ERROR"
		}
		return "OK " + ts.IN(parts[1])
	case "EX":
		if len(parts) != 4 {
			return "ERROR"
		}
		svcID, err := strconv.Atoi(parts[3])
		if err != nil {
			return "ERROR"
		}
		if ts.EX(parts[1], parts[2], svcID) {
			return "OK"
		}
		return "NO-SERVICE"
	default:
		return "ERROR"
	}
}
