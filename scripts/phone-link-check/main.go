//go:build linux && cgo

// Exercise the library through wireguard-go and a synthetic in-process network.
// This test never creates a system interface, talks to an iPhone or changes a
// location. The synthetic keys are never written to disk.
package main

/*
#cgo LDFLAGS: -L${SRCDIR}/../../.build/phone-link-check/release -lelsepin_route_index -ldl -lpthread -lm
#include <stdint.h>
extern int32_t ep_phone_link_start(const uint8_t *, const uint8_t *);
extern void ep_phone_link_stop(void);
*/
import "C"
import (
	"bytes"
	"context"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"fmt"
	"golang.zx2c4.com/wireguard/conn"
	"golang.zx2c4.com/wireguard/device"
	"golang.zx2c4.com/wireguard/tun/netstack"
	"io"
	"net/netip"
	"os/exec"
	"strings"
	"time"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}

// Enforce the complete profile contract before using those same keys,
// endpoints, MTU and addresses with the independent WireGuard implementation.
func checkProfile(client, server []byte) {
	clientKey := base64.StdEncoding.EncodeToString(client)
	peerKey := base64.StdEncoding.EncodeToString(server)
	cmd := exec.Command("../../.build/phone-link-check/check-profile")
	cmd.Stdin = strings.NewReader(clientKey + "\n" + peerKey + "\n")
	raw, err := cmd.Output()
	check(err)
	expected := fmt.Sprintf(`[Interface]
PrivateKey = %s
Address = 10.77.42.2/32
MTU = 1280

[Peer]
PublicKey = %s
AllowedIPs = 10.77.42.1/32
Endpoint = 127.0.0.1:52183`, clientKey, peerKey)
	if strings.TrimSpace(string(raw)) != expected {
		panic("Unexpected Swift WireGuard profile, contents withheld")
	}
}

func main() {
	for i := 0; i < 4; i++ {
		checkPeer()
	}
}

func checkPeer() {
	server, err := ecdh.X25519().GenerateKey(rand.Reader)
	check(err)
	client, err := ecdh.X25519().GenerateKey(rand.Reader)
	check(err)
	checkProfile(client.Bytes(), server.PublicKey().Bytes())
	sec := server.Bytes()
	pub := client.PublicKey().Bytes()
	if C.ep_phone_link_start((*C.uint8_t)(&sec[0]), (*C.uint8_t)(&pub[0])) != 1 {
		panic("peer start")
	}
	defer C.ep_phone_link_stop()
	ip := netip.MustParseAddr("10.77.42.2")
	tun, vnet, err := netstack.CreateNetTUN([]netip.Addr{ip}, nil, 1280)
	check(err)
	peer := device.NewDevice(tun, conn.NewDefaultBind(), device.NewLogger(device.LogLevelSilent, ""))
	defer peer.Close()
	check(peer.IpcSet(fmt.Sprintf("private_key=%x\npublic_key=%x\nallowed_ip=10.77.42.1/32\nendpoint=127.0.0.1:52183\n", client.Bytes(), server.PublicKey().Bytes())))
	check(peer.Up())
	local, err := vnet.ListenTCPAddrPort(netip.MustParseAddrPort("10.77.42.2:49152"))
	check(err)
	defer local.Close()
	// Echo the random payload back over the simulated service connection.
	go func() {
		for {
			c, e := local.Accept()
			if e != nil {
				return
			}
			go func() { defer c.Close(); io.Copy(c, c) }()
		}
	}()
	dst := netip.MustParseAddrPort("10.77.42.1:49152")
	good := 0
	for i := 0; i < 12; i++ {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		link, err := vnet.DialContextTCPAddrPort(ctx, dst)
		cancel()
		if err != nil {
			fmt.Println("synthetic dial failed", i)
			continue
		}
		check(link.SetDeadline(time.Now().Add(4 * time.Second)))
		send := make([]byte, 32768)
		_, err = rand.Read(send)
		check(err)
		_, err = link.Write(send)
		check(err)
		recv := make([]byte, len(send))
		_, err = io.ReadFull(link, recv)
		check(err)
		if !bytes.Equal(send, recv) {
			panic("echo changed")
		}
		link.Close()
		good++
	}
	fmt.Println("verified 32KiB payloads", good, "of 12 connections")
	if good != 12 {
		panic("incomplete WireGuard round trip")
	}
}
