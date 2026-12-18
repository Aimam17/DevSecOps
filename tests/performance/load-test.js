// k6 load test for sample-api. Runs in the QA pipeline after deploy:
//   k6 run -e BASE_URL=https://sample-api.qa.example.com tests/performance/load-test.js
// Thresholds fail the job (and therefore the QA stage) when latency or error budgets are exceeded.
import http from "k6/http";
import { check, sleep } from "k6";

const BASE = __ENV.BASE_URL || "http://localhost:8080";

export const options = {
  scenarios: {
    steady: { executor: "constant-arrival-rate", rate: 50, timeUnit: "1s", duration: "3m", preAllocatedVUs: 20, maxVUs: 100 },
    spike: { executor: "ramping-arrival-rate", startRate: 10, timeUnit: "1s", startTime: "3m",
      stages: [{ target: 200, duration: "30s" }, { target: 200, duration: "1m" }, { target: 10, duration: "30s" }],
      preAllocatedVUs: 50, maxVUs: 300 },
  },
  thresholds: {
    http_req_failed: ["rate<0.01"],
    "http_req_duration{endpoint:create}": ["p(95)<300", "p(99)<800"],
    "http_req_duration{endpoint:get}": ["p(95)<150"],
    checks: ["rate>0.99"],
  },
};

export default function () {
  const ref = `k6-${__VU}-${__ITER}`;
  const res = http.post(`${BASE}/api/v1/payments`, JSON.stringify({ amount: "12.50", currency: "USD", reference: ref }),
    { headers: { "Content-Type": "application/json" }, tags: { endpoint: "create" } });
  check(res, { "created 201": (r) => r.status === 201 });
  if (res.status === 201) {
    const got = http.get(`${BASE}/api/v1/payments/${res.json("id")}`, { tags: { endpoint: "get" } });
    check(got, { "read back 200": (r) => r.status === 200 });
  }
  sleep(0.1);
}
