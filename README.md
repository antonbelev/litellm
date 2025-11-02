# LiteLLM + Langfuse with Local Models

Run LiteLLM proxy with Cloud Langfuse observability, using FREE local models via Ollama. No API keys required!

## What's This?

- **LiteLLM Proxy** - Unified interface for multiple LLM providers (port 4000)
- **Ollama** - Local LLM server for running models without API keys
- **Cloud Langfuse** - Hosted observability and tracing at https://cloud.langfuse.com
- **PostgreSQL** - Database for LiteLLM

## Free Local Models Included

- **Qwen2.5-0.5B** (~500MB) - Fast and surprisingly capable for its size
- **Phi-3.5-mini** (~2.2GB) - More powerful, still runs efficiently on CPU

Both models work WITHOUT any API keys!

## Prerequisites

- Docker & Docker Compose
- Langfuse Cloud account (free at https://cloud.langfuse.com)
- Optional: API keys for OpenAI, Anthropic, etc. (if you want to use those too)

## Quick Start

### 1. Get Langfuse Cloud Credentials

1. Go to https://cloud.langfuse.com
2. Create an account (free tier available)
3. Create a new project
4. Navigate to **Settings** → **API Keys**
5. Click **"Create new API key"**
6. Copy both keys that are generated:
   - `Public Key` (starts with `pk-lf-...`)
   - `Secret Key` (starts with `sk-lf-...`)

   **Important**: The Secret Key is only shown once, so copy it immediately!

### 2. Configure Environment

```bash
# Copy the example environment file
cp .env.example .env

# Edit .env and set:
# - POSTGRES_PASSWORD (any secure password)
# - LITELLM_MASTER_KEY (any secret key, e.g., sk-your-secret-key)
# - LANGFUSE_PUBLIC_KEY (from step 1)
# - LANGFUSE_SECRET_KEY (from step 1)
```

Note: You DON'T need `OPENAI_API_KEY` or `ANTHROPIC_API_KEY` for local models!

### 3. Start Services

```bash
docker compose up -d
```

This starts:
- PostgreSQL
- Ollama (local model server)
- LiteLLM proxy

### 4. Pull Local Models

**IMPORTANT**: The models are not included in the Docker images. You must pull them manually after starting the services.

Wait about a minute for services to start, then pull the models:

```bash
# Pull Qwen2.5 (500MB - fastest, ~30 seconds)
docker exec ollama ollama pull qwen2.5:0.5b

# Pull Phi-3.5 (2.2GB - more capable, ~3-4 minutes)
docker exec ollama ollama pull phi3.5
```

**Verify models are installed**:
```bash
docker exec ollama ollama list
```

You should see both models listed with their sizes.

### 5. Test Your Setup

```bash
# Test with Qwen2.5
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_LITELLM_MASTER_KEY" \
  -d '{
    "model": "qwen2.5",
    "messages": [{"role": "user", "content": "Hello! Tell me a joke."}]
  }'

# Test with Phi-3.5
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_LITELLM_MASTER_KEY" \
  -d '{
    "model": "phi3.5",
    "messages": [{"role": "user", "content": "Explain quantum computing briefly."}]
  }'
```

Replace `YOUR_LITELLM_MASTER_KEY` with the value from your `.env` file.

### 6. Create a Virtual Key (Optional but Recommended)

For testing API requests, create a virtual key:

1. Go to LiteLLM Admin UI: http://localhost:4000/ui
2. Navigate to "Virtual Keys" section
3. Click "Create New Key"
4. Copy the generated key (starts with `sk-...`)
5. Add to your `.env` file:
   ```bash
   LITELLM_VIRTUAL_KEY=sk-your-generated-key-here
   ```

This key can be used for making API requests and will be tracked separately in logs.

### 7. Test the Setup

Run the included test script to verify everything works:

```bash
./test-user-session-tracking.sh
```

This will:
- Send test messages to both models
- Create sample users (alice@, bob@, charlie@, diana@, eve@example.com)
- Demonstrate multi-turn conversations with session tracking
- Add tags and custom metadata

The script takes a few minutes to complete as it waits for each model response.

### 8. View Traces in Langfuse

Go to https://cloud.langfuse.com and you'll see all your requests logged automatically!

Check these sections:
- **Users** - See all tracked users with usage metrics
- **Sessions** - Replay multi-turn conversations (look for "session-math-101")
- **Traces** - All requests with full metadata, tags, and timing

## Available Endpoints

- **LiteLLM Proxy**: http://localhost:4000
- **LiteLLM UI**: http://localhost:4000/ui
- **Ollama API**: http://localhost:11434
- **PostgreSQL**: localhost:5432 (bound to localhost only)

## Model Comparison

| Model | Size | Speed | Quality | Best For |
|-------|------|-------|---------|----------|
| qwen2.5:0.5b | 500MB | Very Fast | Good | Testing, simple queries |
| phi3.5 | 2.2GB | Fast | Better | General use, reasoning tasks |

## Adding More Models

Want to try other free models? Browse https://ollama.com/library

```bash
# Example: Add Llama 3.2 (2GB)
docker exec ollama ollama pull llama3.2:1b
```

Then add to `litellm-config.yaml`:

```yaml
- model_name: llama3.2
  litellm_params:
    model: ollama/llama3.2:1b
    api_base: http://ollama:11434
```

Restart LiteLLM:
```bash
docker compose restart litellm
```

## Using Cloud LLM Providers (Optional)

If you want to add OpenAI, Anthropic, or other providers:

1. Add API keys to `.env`:
```bash
OPENAI_API_KEY=sk-...
ANTHROPIC_API_KEY=sk-ant-...
```

2. Uncomment the relevant sections in `litellm-config.yaml`

3. Restart LiteLLM:
```bash
docker compose restart litellm
```

## Advanced Usage

### User & Session Tracking with Langfuse

Track users and sessions for better observability in Langfuse. All metadata is automatically forwarded to Langfuse.

**Track individual users and conversation sessions:**

```bash
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_LITELLM_MASTER_KEY" \
  -d '{
    "model": "qwen2.5",
    "messages": [{"role": "user", "content": "Hello, how are you?"}],
    "metadata": {
      "trace_user_id": "user-12345",
      "session_id": "conversation-abc-123",
      "tags": ["production", "chatbot"],
      "generation_name": "chat-response",
      "trace_metadata": {
        "user_plan": "premium",
        "user_region": "us-east",
        "app_version": "1.0.0"
      }
    }
  }'
```

**Multi-turn conversation example:**

```bash
# First message in session
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_LITELLM_MASTER_KEY" \
  -d '{
    "model": "qwen2.5",
    "messages": [{"role": "user", "content": "What is Python?"}],
    "metadata": {
      "trace_user_id": "alice@example.com",
      "session_id": "session-2024-001",
      "tags": ["onboarding"]
    }
  }'

# Second message in same session
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_LITELLM_MASTER_KEY" \
  -d '{
    "model": "qwen2.5",
    "messages": [
      {"role": "user", "content": "What is Python?"},
      {"role": "assistant", "content": "Python is a programming language..."},
      {"role": "user", "content": "How do I install it?"}
    ],
    "metadata": {
      "trace_user_id": "alice@example.com",
      "session_id": "session-2024-001",
      "tags": ["onboarding"]
    }
  }'
```

**Metadata fields explained:**

| Field | Required | Description | Example |
|-------|----------|-------------|---------|
| `trace_user_id` | No | Unique user identifier | `"user-123"`, `"user@email.com"` |
| `session_id` | No | Session/conversation ID for grouping traces | `"session-abc"` |
| `tags` | No | Array of tags for categorization | `["production", "chatbot"]` |
| `generation_name` | No | Custom name for this operation | `"chat-response"` |
| `trace_metadata` | No | Custom JSON object with any data | `{"plan": "premium"}` |

**View in Langfuse:**
- **Users**: https://cloud.langfuse.com → Users → See all users and their metrics
- **Sessions**: https://cloud.langfuse.com → Sessions → Replay conversations
- **Traces**: All traces automatically linked to users and sessions

### Model Configuration

Edit `litellm-config.yaml` to:
- Add more models
- Configure model fallbacks
- Set up load balancing
- Adjust logging settings

After changes:
```bash
docker compose restart litellm
```

## Management

### View Logs

```bash
# All services
docker compose logs -f

# Specific service
docker compose logs -f litellm
docker compose logs -f ollama
```

### Check Service Health

```bash
docker compose ps
```

All services should show "healthy".

### Restart Services

```bash
# All services
docker compose restart

# Specific service
docker compose restart litellm
```

### Stop Everything

```bash
docker compose down
```

To remove data volumes too:
```bash
docker compose down -v
```

### Update Images

```bash
docker compose pull
docker compose up -d
```

## Troubleshooting

### Error: "model not found" or Models not responding?

**Cause**: Models haven't been pulled yet. The Ollama container doesn't include model weights by default.

**Solution**: Check if Ollama has the models:
```bash
docker exec ollama ollama list
```

If the list is empty or your model is missing, pull them:
```bash
docker exec ollama ollama pull qwen2.5:0.5b
docker exec ollama ollama pull phi3.5
```

**Note**: Downloaded models are stored in a Docker volume (`litellm_ollama_data`) and persist across container restarts. They're only deleted if you run `docker compose down -v`.

### LiteLLM can't connect to Ollama?

Check health status:
```bash
docker compose ps
```

All services should be "healthy". If not:
```bash
docker compose logs ollama
docker compose logs litellm
```

### No traces in Langfuse?

1. Verify credentials:
   ```bash
   docker compose logs litellm | grep -i langfuse
   ```

2. Check your `.env` file has correct `LANGFUSE_PUBLIC_KEY` and `LANGFUSE_SECRET_KEY`

3. Ensure `success_callback: ["langfuse"]` is in `litellm-config.yaml`

4. Restart LiteLLM:
   ```bash
   docker compose restart litellm
   ```

### Slow responses?

- Qwen2.5-0.5B is very fast, even on CPU
- Phi-3.5 may be slower on older hardware
- Consider using smaller models or adding GPU support to Ollama

### Port conflicts?

Check if ports are available:
```bash
lsof -i :4000  # LiteLLM
lsof -i :5432  # PostgreSQL
lsof -i :11434 # Ollama
```

## Configuration Files

- `docker-compose.yml` - Docker Compose configuration
- `litellm-config.yaml` - LiteLLM proxy configuration (models, callbacks)
- `.env` - Environment variables (not tracked in git)
- `test-user-session-tracking.sh` - Test script for user/session tracking

## Data Storage

### Where is data stored?

All data is stored in Docker volumes on your host machine:

**Ollama Models** (`litellm_ollama_data`):
- Location: `/var/lib/docker/volumes/litellm_ollama_data/_data`
- Contents: Downloaded model weights (Qwen2.5, Phi-3.5, etc.)
- Size: ~2.6GB for both default models

**PostgreSQL Database** (`litellm_postgres_data`):
- Location: `/var/lib/docker/volumes/litellm_postgres_data/_data`
- Contents: LiteLLM configuration, API keys, usage logs

### Managing storage

**Check volume sizes**:
```bash
docker system df -v | grep litellm
```

**Backup models** (to avoid re-downloading):
```bash
docker run --rm -v litellm_ollama_data:/data -v $(pwd):/backup alpine tar czf /backup/ollama-models-backup.tar.gz -C /data .
```

**Restore models**:
```bash
docker run --rm -v litellm_ollama_data:/data -v $(pwd):/backup alpine tar xzf /backup/ollama-models-backup.tar.gz -C /data
```

**Clean everything** (including models):
```bash
docker compose down -v
```

**Warning**: Using `-v` flag will delete all downloaded models and you'll need to pull them again!

## Security Notes

1. **Never commit `.env` to version control** - it contains sensitive credentials
2. Use strong passwords for `POSTGRES_PASSWORD` and `LITELLM_MASTER_KEY`
3. PostgreSQL is bound to `127.0.0.1` only for local access
4. Keep your Langfuse API keys secure
5. Rotate keys regularly

## More Resources

- [LiteLLM Documentation](https://docs.litellm.ai/)
- [Langfuse Documentation](https://langfuse.com/docs)
- [LiteLLM + Langfuse Integration](https://docs.litellm.ai/docs/observability/langfuse_integration)
- [Ollama Documentation](https://docs.ollama.com)
- [Ollama Models](https://ollama.com/library)
- [Langfuse Cloud](https://cloud.langfuse.com)

## Why This Setup?

- **Cost-effective**: Free local models for testing and development
- **Privacy**: Run models locally without sending data to external APIs
- **Observability**: Full tracing and analytics via Cloud Langfuse
- **Flexibility**: Easy to add paid API providers when needed
- **Simple**: Minimal configuration, works out of the box

## Next Steps

1. Try different models from https://ollama.com/library
2. Explore Langfuse analytics at https://cloud.langfuse.com
3. Build applications using the OpenAI-compatible API
4. Add model fallbacks and load balancing in `litellm-config.yaml`
5. Set up custom prompts and fine-tuning with Langfuse
