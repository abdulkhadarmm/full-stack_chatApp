#!/usr/bin/env python3
"""Health-check script for ChatApp HTTP endpoints and Kubernetes pods."""

import json
import os
import subprocess
import sys
import urllib.error
import urllib.request


BASE_URL = os.environ.get("CHATAPP_BASE_URL", "http://127.0.0.1").rstrip("/")
NAMESPACE = os.environ.get("K8S_NAMESPACE", "chat-app")


def check_http(path: str, expected_statuses: tuple[int, ...]) -> bool:
    url = f"{BASE_URL}{path}"
    req = urllib.request.Request(url, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            status = resp.status
    except urllib.error.HTTPError as err:
        status = err.code
    except Exception as exc:
        print(f"[FAIL] {url} -> {exc}")
        return False

    ok = status in expected_statuses
    tag = "OK" if ok else "FAIL"
    print(f"[{tag}] {url} -> HTTP {status} (expected {expected_statuses})")
    return ok


def check_k8s_pods() -> bool:
    env = os.environ.copy()
    env.setdefault("KUBECONFIG", os.path.expanduser("~/.kube/config"))
    try:
        out = subprocess.check_output(
            ["kubectl", "get", "pods", "-n", NAMESPACE, "-o", "json"],
            env=env,
            text=True,
            timeout=10,
        )
    except Exception as exc:
        print(f"[FAIL] kubectl get pods -> {exc}")
        return False

    data = json.loads(out)
    items = data.get("items", [])
    if not items:
        print(f"[FAIL] No pods found in namespace '{NAMESPACE}'")
        return False

    all_ready = True
    for pod in items:
        name = pod["metadata"]["name"]
        phase = pod.get("status", {}).get("phase")
        statuses = pod.get("status", {}).get("containerStatuses", [])
        ready = bool(statuses) and all(c.get("ready", False) for c in statuses)
        tag = "OK" if (phase == "Running" and ready) else "FAIL"
        print(f"[{tag}] pod/{name} -> phase={phase}, ready={ready}")
        if tag == "FAIL":
            all_ready = False
    return all_ready


def main() -> int:
    checks = [
        check_http("/", (200,)),
        check_http("/api/auth/check", (200, 401)),
        check_k8s_pods(),
    ]
    return 0 if all(checks) else 1


if __name__ == "__main__":
    sys.exit(main())
