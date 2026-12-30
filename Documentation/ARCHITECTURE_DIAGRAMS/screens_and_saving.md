# Screens and saving

```mermaid
flowchart LR
  Menu --> Loading --> Playing
  Playing <--> Paused
  Paused -->|"restart from checkpoint"| Loading
  Playing -->|"no resilience left"| Down
  Down --> Loading
  Playing -->|"mission complete"| Debrief
  Debrief -->|"next mission"| Loading
  Playing -->|"final choice"| Ending --> Menu
```

```mermaid
flowchart LR
  A["Campaign state"] --> B["Write temporary file<br/>with checksum"]
  B --> C{"Reads back<br/>correctly?"}
  C -->|no| D["Keep old save<br/>and warn"]
  C -->|yes| E["Copy old save to backup"]
  E --> F["Rename temporary file<br/>over the save"]
```
