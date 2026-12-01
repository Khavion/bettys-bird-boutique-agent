import os

from google.adk.agents import Agent
from google.adk.tools import google_search, AgentTool

# Definition of an agent tool that accesses Grounding with Google Search

# Read the instructions from a file in the same
# directory as this file.
script_dir = os.path.dirname(os.path.abspath(__file__))
instruction_file_path = os.path.join(script_dir, "search-prompt.txt")
with open(instruction_file_path, "r") as f:
  instruction = f.read()

# Model choice: Gemini Flash. The search agent only has to turn a question into
# a Google Search, read the grounded results and summarize them with sources;
# that is a short, latency-sensitive task where Flash is fast and cheap, and
# grounding supplies the up-to-date facts, so Pro's extra reasoning isn't needed.
model = os.environ.get("BETTY_MODEL", "gemini-3-flash-preview")

# google_search cannot be mixed with other tools in one agent, so it lives in
# its own agent that the root agent calls as a tool.
search_agent = Agent(
  name="bird_search_agent",
  description="Answers general questions about birds (species, care, diet, behavior, "
              "habitat) using Grounding with Google Search.",
  instruction=instruction,
  model=model,
  tools=[google_search],
)

search_agent_tool = AgentTool(agent=search_agent)
