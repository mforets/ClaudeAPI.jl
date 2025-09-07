# ClaudeAPI.jl

A simple Julia client for interacting with Anthropic's Claude API.

## Setup

1. Get an API key from [Anthropic Console](https://console.anthropic.com/)
2. Set your API key:
```julia
ENV["ANTHROPIC_API_KEY"] = "your-key-here"
```

## Basic Usage

```julia
using ClaudeAPI

# Simple chat.
response = chat("What is the Julia programming language?")

# Chat with files (supports PDFs, images, text files).
response = chat_with_files(
    "Extract data from this PDF as CSV", 
    "document.pdf"
)

# Quick macro for simple queries.
@chat "What is the capital of France?"
```

## File Support

- **PDFs**: Automatically processed and analyzed.
- **Images**: PNG, JPEG, GIF, WebP.
- **Text files**: TXT, MD, CSV, JSON, Julia files.

## Configuration

```julia
# Custom client.
client = ClaudeClient(
    api_key="your-key",
    model="claude-sonnet-4-20250514",
    max_tokens=4096
)

# Use custom client.
chat(client, "Your message")
```

## Dependencies

- HTTP.jl
- JSON3.jl
- Base64 (built-in)

That's it!
