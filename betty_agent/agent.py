import os

from google.adk.agents import Agent
from google.adk.sessions import InMemorySessionService
from toolbox_core import ToolboxSyncClient

from .datastore import datastore_search_tool
from .search_agent import search_agent_tool

# Configure short-term session to use the in-memory service
session_service = InMemorySessionService()

# Read the instructions from a file in the same
# directory as this agent.py file.
script_dir = os.path.dirname(os.path.abspath(__file__))
instruction_file_path = os.path.join(script_dir, "agent-prompt.txt")
with open(instruction_file_path, "r") as f:
    instruction = f.read()

# Model choice: Gemini Flash. A customer service agent needs fast, low-cost
# turns and reliable function calling more than deep reasoning; the hard facts
# (prices, hours, staff) come from tools, not from the model. Flash handles
# tool selection well at a fraction of Pro's latency and price.
# gemini-3-flash-preview is the current Flash model the lab project can call on
# the global Vertex AI endpoint (gemini-2.5-flash returned 404 there). Override
# with BETTY_MODEL if your project has a different Flash version.
model = os.environ.get("BETTY_MODEL", "gemini-3-flash-preview")

# Product prices come from the Cloud SQL database through MCP Toolbox
toolbox_url = os.environ.get("TOOLBOX_URL", "http://127.0.0.1:5000")
print(f"Connecting to Toolbox at {toolbox_url}")
db_client = ToolboxSyncClient(toolbox_url)

# Set up the tools that we will be using for the root agent
tools=[
    db_client.load_tool("get_product_price"),
    db_client.load_tool("list_products"),
    datastore_search_tool,
    search_agent_tool,
]

# Create our agent
root_agent = Agent(
    name="bettys_bird_boutique_agent",
    description="Customer service agent for Betty's Bird Boutique. Answers questions about "
                "product prices, the store (hours, history, staff) and birds in general. "
                "It does not take orders.",
    instruction=instruction,
    model=model,
    tools=tools,
)
