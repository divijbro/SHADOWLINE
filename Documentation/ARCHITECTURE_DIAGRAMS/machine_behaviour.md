# Machine behaviour

```mermaid
stateDiagram-v2
  [*] --> Patrol
  Patrol --> Look: hears or glimpses something
  Look --> Patrol: nothing there
  Look --> Hunt: sees the player clearly
  Patrol --> Hunt: sees the player clearly
  Hunt --> Search: loses sight
  Search --> Hunt: sees the player again
  Search --> Patrol: gives up
  Patrol --> Stunned: pulse
  Look --> Stunned: pulse
  Hunt --> Stunned: pulse
  Search --> Stunned: pulse
  Stunned --> Search: recovers
  Stunned --> [*]: second pulse shuts it down
```
