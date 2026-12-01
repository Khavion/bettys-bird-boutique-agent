# Betty's Bird Boutique customer service agent

A Google ADK agent that answers customer questions for Betty's Bird Boutique.

| Question type | Tool | Backend |
|---|---|---|
| Product prices | `get_product_price`, `list_products` | Cloud SQL for MySQL through MCP Toolbox for Databases (`tools.yaml`) |
| Hours, history, staff | `datastore_search_tool` | Vertex AI Search data store built from the PDFs in `docs/` |
| General bird questions | `bird_search_agent` (AgentTool) | Gemini with Grounding with Google Search |

The agent does not take orders. Model: Gemini Flash (see the comment in `betty_agent/agent.py`).

## Run it in Cloud Shell

```bash
bash scripts/setup_gcp.sh          # Cloud SQL + data, bucket, Vertex AI Search, ~/.betty.env
source ~/.betty.env
bash scripts/run_toolbox.sh &      # MCP Toolbox on 127.0.0.1:5000
python -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt
adk web --port 8000 --allow_origins "https://8000-$WEB_HOST"   # Web Preview on port 8000, pick betty_agent
```

Notes from running it in the Udacity lab project:

- `BETTY_MODEL` picks the Gemini model (`gemini-3-flash-preview` on the `global` endpoint in `~/.betty.env`). The lab project could not call `gemini-2.5-flash`; `bash scripts/check_models.sh` lists what a project can use.
- Behind Cloud Shell Web Preview the dev UI loads blank unless the preview origin is allowed. `WEB_HOST` is the host part of the preview URL after `8000-`.
- If the Vertex AI Search data store call fails on the first try, rerun `bash scripts/setup_search.sh`.

## Test run evidence

All screenshots in `screenshots/` come from one ADK web session, `090c5d94-6679-42b6-9c1c-7d564bef71fc` (shown in `00_session_id.jpg`). Each one has an event selected so the left panel shows the tool request or response.

| Question | Tool | Screenshots |
|---|---|---|
| How much does the Bluebird House cost? | `get_product_price` returns $35.50 | 01, 02 |
| Do you sell a hummingbird swing? | `get_product_price` returns nothing, then `list_products`; the agent says it isn't carried and suggests the Bird Feeder | 03, 04, 05 |
| What are your store hours, and who founded the store? | `datastore_search_tool`, twice | 06 to 09 |
| What are the current trends in backyard birdwatching this winter? | `bird_search_agent` (Google Search grounding); the answer ends with a Sources line | 10, 11, 12 |
