#!/bin/bash

echo " blockchain state"

RPC="http://127.0.0.1:8545"

BLOCK=$(cast block latest --rpc-url $RPC 2>/dev/null)
BLOCK_NUM=$(echo "$BLOCK" | grep "number" | awk '{print $2}')
TX_COUNT=$(echo "$BLOCK" | grep "tnxs" | wc -l)

echo "Latest Block: #$BLOCK_NUM"
echo "Txns in block: $TX_COUNT"
echo ""

VAULT="0x68B1D87F95878fE05B998F19b66F4baba5De1aed"
WETH="0x5FbDB2315678afecb367f032d93F642f64180aa3"
BTC="0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512"
STATIC_ABTC="0xB7f8BC63BbcaD18155201308C8f3540b07f84F5e"

ALICE="0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf"
BOB="0x2B5AD5c4795c026514f8317c7a215E218DcCD6cF"
CHARLIE="0x6813Eb9362372EEF6200f3b1dbC3f819671cBA69"

echo "accnt balances"

echo "alice ($ALICE):"
ALICE_ETH=$(cast balance $ALICE --rpc-url $RPC 2>/dev/null | cut -c1-6)
ALICE_WETH=$(cast call $WETH "balanceOf(address)" $ALICE --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
ALICE_BTC=$(cast call $BTC "balanceOf(address)" $ALICE --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
echo " ETH: ${ALICE_ETH} | wETH: ${ALICE_WETH} | BTC: ${ALICE_BTC}"

# Bob balances  
echo "bob ($BOB):"
BOB_ETH=$(cast balance $BOB --rpc-url $RPC 2>/dev/null | cut -c1-6)
BOB_WETH=$(cast call $WETH "balanceOf(address)" $BOB --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
BOB_BTC=$(cast call $BTC "balanceOf(address)" $BOB --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
echo "  ETH: ${BOB_ETH} | wETH: ${BOB_WETH} | BTC: ${BOB_BTC}"

# Charlie balances
echo "Charlie ($CHARLIE):"
CHARLIE_ETH=$(cast balance $CHARLIE --rpc-url $RPC 2>/dev/null | cut -c1-6)
CHARLIE_WETH=$(cast call $WETH "balanceOf(address)" $CHARLIE --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
CHARLIE_BTC=$(cast call $BTC "balanceOf(address)" $CHARLIE --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
echo " ETH: ${CHARLIE_ETH} | wETH: ${CHARLIE_WETH} | BTC: ${CHARLIE_BTC}"

echo "pool state:"
echo ""
VA=$(echo "$ALICE_WETH + $CHARLIE_WETH + $BOB_WETH" | bc)
VB=$(echo "$ALICE_BTC + $CHARLIE_BTC + $BOB_BTC" | bc)
VAULT_WETH=$(cast call $WETH "balanceOf(address)" $VAULT --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
VAULT_BTC=$(cast call $BTC "balanceOf(address)" $VAULT --rpc-url $RPC 2>/dev/null | xargs printf "%d\n" 2>/dev/null | awk '{print $1/1e18}' 2>/dev/null || echo "0")
echo "prrivacy Vault ($VAULT):"
echo "  wETH: ${VA} | BTC: ${VB}"

echo ""
