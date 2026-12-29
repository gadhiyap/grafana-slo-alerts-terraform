# Error budget burn

**What it means:** the service is failing often enough to miss its 30-day SLO if nothing changes.

| Alert | Windows | Burn rate | Error ratio at 99.9% | Do this |
| --- | --- | --- | --- | --- |
| fast (page) | 1h and 5m | 14.4x | 1.44% | Act now |
| medium (page) | 6h and 30m | 6x | 0.6% | Act now |
| slow (ticket) | 3d and 6h | 1x | 0.1% | Fix in working hours |

## Triage

1. Open the dashboard from the alert. Look at **Burn rate by window**.
   - The 5m line is high: it is still happening. Go on to step 2.
   - The 5m line is back near 0: it has stopped. Skip to **After**.
2. Look at **Requests per second by status code**.
   - Total traffic is normal and 5xx is up: the service or something it calls is broken.
   - Total traffic is far below normal: a few errors can look like a high ratio. Check why traffic fell.
3. Ask what changed just before the errors began: a deploy, a config change, a dependency.
4. Undo that change first. Look for the root cause once users are fine.

## In the demo

The failure is a switch. Turn it off:

```bash
curl -X POST 'http://localhost:8080/fail?rate=0'
```

## After

- The page resolves on its own once the short window drops below the line. For the fast alert that takes about 5 minutes.
- Work out how much of the 30-day budget the incident spent. If most of it is gone, slow down risky releases until it recovers.
- If the alert fired and users noticed nothing, review the SLO target before you touch the alert.
