// Steady load + availability check during chaos drill (ansible/chaos.yml). Every request: web -> api -> database
// Env: TARGET_URL, RATE (req/s), DURATION, MIN_SUCCESS (share of good answers)
import http from "k6/http";
import { check } from "k6";

export const options = {
  scenarios: {
    site: {
      executor: "constant-arrival-rate", // Fixed req/s - slow site does NOT lower load
      rate: Number(__ENV.RATE || 2),
      timeUnit: "1s",
      duration: __ENV.DURATION || "3m",
      preAllocatedVUs: 20,
      maxVUs: 100,
    },
  },
  thresholds: {
    checks: [`rate>=${__ENV.MIN_SUCCESS || 0.999}`],
    http_req_duration: ["p(95)<2000"],
  },
  summaryTrendStats: ["avg", "p(95)", "max"],
};

export default function () {
  const res = http.get(__ENV.TARGET_URL, { timeout: "10s" });
  // Text = time from database - whole chain answered, NOT a cached or error page
  check(res, { "site answers with data": (r) => r.status === 200 && r.body.includes("Welcome, it's") });
}
