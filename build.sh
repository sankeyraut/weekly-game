#!/bin/bash

# Build script for Rust Lambda
cargo build --release --target x86_64-unknown-linux-musl
cp target/x86_64-unknown-linux-musl/release/speed-click-lambda bootstrap
