package main

import (
	"crypto/tls"
	"crypto/x509"
	_ "embed"
	"sync"
)

// Go's system certificate check calls SecTrustCopyCertificateChain, which only
// exists on iOS 15+, and aborts on iOS 14. Ship our own roots instead.
//
//go:embed roots.pem
var rootsPEM []byte

var roots = sync.OnceValue(func() *x509.CertPool {
	p := x509.NewCertPool()
	p.AppendCertsFromPEM(rootsPEM)
	return p
})

func tlsConf() *tls.Config { return &tls.Config{RootCAs: roots(), MinVersion: tls.VersionTLS12} }
