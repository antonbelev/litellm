#!/bin/bash

# Test User & Session Tracking with LiteLLM + Langfuse
# This script demonstrates how to track users and sessions

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
LITELLM_URL="http://localhost:4000"

# Try to load from .env file if environment variables not set
if [ -f ".env" ]; then
  if [ -z "$LITELLM_VIRTUAL_KEY" ]; then
    export LITELLM_VIRTUAL_KEY=$(grep -E "^LITELLM_VIRTUAL_KEY=" .env | cut -d '=' -f2 | cut -d '#' -f1 | xargs)
  fi
  if [ -z "$LITELLM_MASTER_KEY" ]; then
    export LITELLM_MASTER_KEY=$(grep -E "^LITELLM_MASTER_KEY=" .env | cut -d '=' -f2 | cut -d '#' -f1 | xargs)
  fi
fi

# Use virtual key if available, otherwise fall back to master key
if [ -n "$LITELLM_VIRTUAL_KEY" ]; then
  API_KEY="$LITELLM_VIRTUAL_KEY"
  echo -e "${GREEN}Using virtual key: ${API_KEY:0:8}...${NC}\n"
else
  API_KEY="${LITELLM_MASTER_KEY:-}"
  if [ -z "$API_KEY" ]; then
    echo -e "${YELLOW}Error: No API key found!${NC}"
    echo -e "${YELLOW}Please set LITELLM_VIRTUAL_KEY in your .env file.${NC}"
    echo -e "${YELLOW}Create a virtual key at: http://localhost:4000/ui${NC}\n"
    exit 1
  fi
  echo -e "${YELLOW}Warning: Using master key. Consider creating a virtual key at http://localhost:4000/ui${NC}"
  echo -e "${GREEN}Using master key: ${API_KEY:0:8}...${NC}\n"
fi

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Testing LiteLLM User & Session Tracking${NC}"
echo -e "${BLUE}========================================${NC}\n"

# Test 1: Single user message with full metadata
echo -e "${GREEN}Test 1: Single message with user tracking${NC}"
RESPONSE=$(curl -s -X POST "${LITELLM_URL}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d '{
    "model": "qwen2.5",
    "messages": [{"role": "user", "content": "Hello! My name is Alice."}],
    "metadata": {
      "trace_user_id": "alice@example.com",
      "session_id": "session-demo-001",
      "tags": ["demo", "test"],
      "generation_name": "greeting",
      "trace_metadata": {
        "user_plan": "free",
        "app_version": "1.0.0",
        "platform": "web"
      }
    }
  }')

# Check if response is valid JSON and extract content
if echo "$RESPONSE" | jq -e '.choices[0].message.content' > /dev/null 2>&1; then
  echo "$RESPONSE" | jq -r '.choices[0].message.content'
else
  echo -e "${YELLOW}Response (raw):${NC}"
  echo "$RESPONSE" | jq '.' 2>/dev/null || echo "$RESPONSE"
fi

echo -e "\n${YELLOW}→ Check Langfuse for user: alice@example.com${NC}\n"
sleep 2

# Test 2: Multi-turn conversation (same session)
echo -e "${GREEN}Test 2: Multi-turn conversation (session replay)${NC}"

echo "Message 1/3 (this may take 10-20 seconds)..."
FULL_RESPONSE_1=$(curl -s -X POST "${LITELLM_URL}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d '{
    "model": "qwen2.5",
    "messages": [{"role": "user", "content": "What is 2+2?"}],
    "metadata": {
      "trace_user_id": "bob@example.com",
      "session_id": "session-math-101",
      "tags": ["math", "tutorial"]
    }
  }')

RESPONSE_1=$(echo "$FULL_RESPONSE_1" | jq -r '.choices[0].message.content // "Error: No response"')
echo "Response: $RESPONSE_1"
sleep 2

echo "Message 2/3 (this may take 10-20 seconds)..."
# Use jq to properly escape the JSON
FULL_RESPONSE_2=$(curl -s -X POST "${LITELLM_URL}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$(jq -n --arg resp1 "$RESPONSE_1" '{
    "model": "qwen2.5",
    "messages": [
      {"role": "user", "content": "What is 2+2?"},
      {"role": "assistant", "content": $resp1},
      {"role": "user", "content": "And what is 3+3?"}
    ],
    "metadata": {
      "trace_user_id": "bob@example.com",
      "session_id": "session-math-101",
      "tags": ["math", "tutorial"]
    }
  }')")

RESPONSE_2=$(echo "$FULL_RESPONSE_2" | jq -r '.choices[0].message.content // "Error: No response"')
echo "Response: $RESPONSE_2"
sleep 2

echo "Message 3/3 (this may take 10-20 seconds)..."
# Use jq to properly escape the JSON
FULL_RESPONSE_3=$(curl -s -X POST "${LITELLM_URL}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${API_KEY}" \
  -d "$(jq -n --arg resp1 "$RESPONSE_1" --arg resp2 "$RESPONSE_2" '{
    "model": "qwen2.5",
    "messages": [
      {"role": "user", "content": "What is 2+2?"},
      {"role": "assistant", "content": $resp1},
      {"role": "user", "content": "And what is 3+3?"},
      {"role": "assistant", "content": $resp2},
      {"role": "user", "content": "Great! Thanks for your help."}
    ],
    "metadata": {
      "trace_user_id": "bob@example.com",
      "session_id": "session-math-101",
      "tags": ["math", "tutorial"]
    }
  }')")

RESPONSE_3=$(echo "$FULL_RESPONSE_3" | jq -r '.choices[0].message.content // "Error: No response"')
echo "Response: $RESPONSE_3"
echo -e "\n${YELLOW}→ Check Langfuse Sessions for: session-math-101${NC}\n"
sleep 2

# Test 3: Multiple users
echo -e "${GREEN}Test 3: Multiple different users${NC}"

for user in charlie@example.com diana@example.com eve@example.com; do
  echo "Sending message from: $user (please wait 10-20 seconds)..."
  RESPONSE=$(curl -s -X POST "${LITELLM_URL}/v1/chat/completions" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${API_KEY}" \
    -d '{
      "model": "qwen2.5",
      "messages": [{"role": "user", "content": "Hi, I am '"${user}"'"}],
      "metadata": {
        "trace_user_id": "'"${user}"'",
        "tags": ["multi-user-test"]
      }
    }')
  echo "$RESPONSE" | jq -r '.choices[0].message.content // "Error: No response"'
  sleep 2
done

echo -e "\n${YELLOW}→ Check Langfuse Users to see all 3 users${NC}\n"

# Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Test Complete!${NC}"
echo -e "${BLUE}========================================${NC}\n"

echo -e "${GREEN}What to check in Langfuse:${NC}"
echo "1. Users view: https://cloud.langfuse.com/project/<your-project>/users"
echo "   - Should see: alice@example.com, bob@example.com, charlie@example.com, diana@example.com, eve@example.com"
echo ""
echo "2. Sessions view: https://cloud.langfuse.com/project/<your-project>/sessions"
echo "   - session-demo-001: 1 trace (Alice's greeting)"
echo "   - session-math-101: 3 traces (Bob's math conversation - replay it!)"
echo ""
echo "3. Traces view: All traces should have user_id and session_id linked"
echo "   - Tags should be visible"
echo "   - Custom metadata should appear in trace details"
echo ""
echo -e "${YELLOW}Note: It may take a few seconds for data to appear in Langfuse${NC}"
