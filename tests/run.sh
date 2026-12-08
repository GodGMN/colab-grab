#!/usr/bin/env bash
# Runs colab-grab against a fake `colab` that answers 503, 400 and success on cue.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/colab" <<'FAKE'
#!/usr/bin/env bash
[ "$1" = sessions ] && { cat "$FAKE_DIR/sessions" 2>/dev/null; exit 0; }
n=$(cat "$FAKE_DIR/count" 2>/dev/null || echo 0)
case "$5" in
  A100) echo "[colab] Backend rejected accelerator 'A100'."; exit 1 ;;
  L4) n=$((n + 1)); echo "$n" > "$FAKE_DIR/count"
      [ "$n" -ge 3 ] && { echo "[colab] Session READY."; exit 0; }
      echo "[colab] Backend returned HTTP 503 while allocating L4."; exit 1 ;;
  G4) echo "[colab] Backend returned HTTP 503 while allocating G4."; exit 1 ;;
  *) echo "boom"; exit 1 ;;
esac
FAKE
chmod +x "$tmp/colab"
sed 's/^  sleep .*/  sleep 0/' "$here/../colab-grab" > "$tmp/grab"

fail=0
check() { # name, expected exit code, expected output fragment, args...
  local name=$1 want=$2 frag=$3; shift 3
  rm -f "$tmp/count"
  out=$(PATH="$tmp:$PATH" FAKE_DIR="$tmp" bash "$tmp/grab" "$@" 2>&1); rc=$?
  if [ "$rc" -eq "$want" ] && grep -q -- "$frag" <<< "$out"; then echo "ok   $name"
  else echo "FAIL $name (rc=$rc)"; echo "$out" | sed 's/^/     /'; fail=1; fi
}

check "retries 503 until it gets the GPU" 0 "GRABBED L4" -s t --gpu L4
check "drops a GPU on 400, keeps trying the rest" 0 "A100 rejected" -s t --gpu A100,L4
check "exits 2 when every GPU has no quota" 2 "no GPU left" -s t --gpu A100
check "exits 3 when max-wait runs out" 3 "no capacity after" -s t --gpu G4 --max-wait 0s
check "stops on an unknown error" 1 "boom" -s t --gpu T4
check "rejects an unknown GPU name" 1 "unknown GPU" -s t --gpu P100
echo "[t] Hardware: T4" > "$tmp/sessions"
check "refuses an existing session name" 1 "already exists" -s t --gpu L4
exit $fail
