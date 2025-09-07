"A simple Julia client for interacting with Anthropic's Claude API."
module ClaudeAPI

using HTTP
using JSON3
using Base64
using Printf

export
  ClaudeClient,
  FileContent,
  send_message,
  chat,
  @chat,
  chat_with_files,
  extract_response_text,
  setup_api_key,
  example_usage,
  print_models,
  list_models,
  get_model_info

"A Julia client for interacting with Anthropic's Claude API."
mutable struct ClaudeClient
  "Your Anthropic API key."
  api_key::String
  "Base URL for the API."
  base_url::String
  "Model to use."
  model::String
  "Maximum tokens in response."
  max_tokens::Int

  function ClaudeClient(api_key::String=get(ENV, "ANTHROPIC_API_KEY", "");
    base_url::String="https://api.anthropic.com",
    model::String="claude-sonnet-4-20250514",
    max_tokens::Int=4096)
    new(api_key, base_url, model, max_tokens)
  end
end

"Client with default options."
const DEFAULT_CLIENT = ClaudeClient(ENV["ANTHROPIC_API_KEY"])

const DEFAULT_SYSTEM_PROMPT = """
Always reply in concise and technical terms.
Omit unnecessary words.
No explanations unless explicitly requested.
"""

"Helper function to set up your API key."
function setup_api_key()
  println("To use this Claude API client, you need to:")
  println("1. Get an API key from https://console.anthropic.com/")
  println("2. Set the environment variable: ENV[\"ANTHROPIC_API_KEY\"] = \"your-key-here\"")
  println("3. Or pass it directly when creating the client: ClaudeClient(\"your-key-here\")")
end

"Represents a file to be uploaded to Claude."
struct FileContent
  "Path to the file."
  path::String
  "MIME type of the file."
  media_type::String
  "File content as bytes."
  data::Vector{UInt8}
end

"Create a FileContent from a file path, automatically detecting MIME type."
function FileContent(path::String)
  if !isfile(path)
    throw(ArgumentError("File not found: $path"))
  end

  data = read(path)
  media_type = detect_mime_type(path)

  FileContent(path, media_type, data)
end

"""
Detect MIME type based on file extension.
"""
function detect_mime_type(path::String)::String
  ext = lowercase(splitext(path)[2])

  mime_types = Dict(
    ".txt" => "text/plain",
    ".md" => "text/markdown",
    ".csv" => "text/csv",
    ".json" => "application/json",
    ".xml" => "application/xml",
    ".pdf" => "application/pdf",
    ".png" => "image/png",
    ".jpg" => "image/jpeg",
    ".jpeg" => "image/jpeg",
    ".gif" => "image/gif",
    ".webp" => "image/webp",
    ".jl" => "text/plain",
    ".py" => "text/plain",
    ".js" => "text/javascript",
    ".html" => "text/html",
    ".css" => "text/css"
  )

  get(mime_types, ext, "application/octet-stream")
end

"Create message content with optional file attachments."
function create_message_content(text::String, files::Vector{FileContent}=FileContent[])
  content = Any[]

  # Add text content.
  if !isempty(text)
    push!(content, Dict("type" => "text", "text" => text))
  end

  # Add file contents.
  for file in files
    if startswith(file.media_type, "image/") || file.media_type == "application/pdf"
      # Handle images and PDFs as base64-encoded content.
      encoded_data = base64encode(file.data)
      push!(content, Dict(
        "type" => file.media_type == "application/pdf" ? "document" : "image",
        "source" => Dict(
          "type" => "base64",
          "media_type" => file.media_type,
          "data" => encoded_data
        )
      ))
    else
      # Handle text-based files as documents.
      file_text = String(file.data)
      document_text = """
<document>
<source>$(basename(file.path))</source>
<document_content>
$file_text
</document_content>
</document>
"""
      if isempty(text)
        push!(content, Dict("type" => "text", "text" => document_text))
      else
        # Prepend document to existing text.
        content[1]["text"] = document_text * "\n\n" * content[1]["text"]
      end
    end
  end

  content
end

"Send a message to Claude with optional file attachments."
function send_message(client::ClaudeClient, message::String;
  files::Vector{FileContent}=FileContent[],
  system::String=DEFAULT_SYSTEM_PROMPT)::Dict

  headers = [
    "Content-Type" => "application/json",
    "x-api-key" => client.api_key,
    "anthropic-version" => "2023-06-01"
  ]

  content = create_message_content(message, files)

  payload = Dict(
    "model" => client.model,
    "max_tokens" => client.max_tokens,
    "messages" => [
      Dict("role" => "user", "content" => content)
    ]
  )

  if !isempty(system)
    payload["system"] = system
  end

  url = "$(client.base_url)/v1/messages"

  try
    response = HTTP.post(url, headers, JSON3.write(payload); connect_timeout=0)

    if response.status == 200
      return JSON3.read(String(response.body))
    else
      error("API request failed with status $(response.status): $(String(response.body))")
    end
  catch e
    if isa(e, HTTP.ExceptionRequest.StatusError)
      error("HTTP Error $(e.status): $(String(e.response.body))")
    else
      rethrow(e)
    end
  end
end

"Extract the text content from Claude's API response."
function extract_response_text(response::Dict)::String
  content = get(response, :content, "")
  if !isempty(content)
    content = content[1]
    get(content, :text)
  else
    ""
  end
end

"Convenience function to chat with Claude while uploading multiple files."
function chat_with_files(client::ClaudeClient, message::String, file_paths::Vector{String}; system::String=DEFAULT_SYSTEM_PROMPT)::String
  files = [FileContent(path) for path in file_paths]
  response = send_message(client, message; files, system)
  extract_response_text(response)
end
chat_with_files(client::ClaudeClient, message::String, file_path::String; system::String=DEFAULT_SYSTEM_PROMPT)::String = chat_with_files(client, message, [file_path]; system)
chat_with_files(message::String, file_paths::Vector{String}; system::String=DEFAULT_SYSTEM_PROMPT)::String = chat_with_files(DEFAULT_CLIENT, message, file_paths; system)
chat_with_files(message::String, file_path::String; system::String=DEFAULT_SYSTEM_PROMPT)::String = chat_with_files(DEFAULT_CLIENT, message, [file_path]; system)

"""
Simple chat function without file uploads.
"""
function chat(client::ClaudeClient, message::String; system::String=DEFAULT_SYSTEM_PROMPT)::String
  response = send_message(client, message; system)
  extract_response_text(response)
end
chat(message::String; kwargs...)::String = chat(DEFAULT_CLIENT, message; kwargs...)

macro chat(arg::String)
  chat(arg)
end

"Fetch all available Claude models from the API."
function list_models(client::ClaudeClient)::Dict
  headers = [
    "x-api-key" => client.api_key,
    "anthropic-version" => "2023-06-01"
  ]

  url = "$(client.base_url)/v1/models"

  try
    response = HTTP.get(url, headers; connect_timeout=0)

    if response.status == 200
      return JSON3.read(String(response.body))
    else
      error("API request failed with status $(response.status): $(String(response.body))")
    end
  catch e
    if isa(e, HTTP.ExceptionRequest.StatusError)
      error("HTTP Error $(e.status): $(String(e.response.body))")
    else
      rethrow(e)
    end
  end
end

"List and print all available Claude models in a nicely formatted way."
function print_models(client::ClaudeClient; detailed::Bool=false)
  println("🤖 Fetching available Claude models...")

  try
    models_response = list_models(client)
    models = models_response[:data]

    println("\n📋 Available Claude Models:")
    println("="^60)

    if detailed
      println(@sprintf("%-4s %-35s %-25s %-12s", "#", "Model ID", "Display Name", "Created"))
      println("-"^76)
    else
      println(@sprintf("%-4s %-35s %-25s", "#", "Model ID", "Display Name"))
      println("-"^64)
    end

    for (i, model) in enumerate(models)
      model_id = get(model, "id", "Unknown")
      display_name = get(model, "display_name", "Unknown")

      if detailed
        created_at = get(model, "created_at", "Unknown")
        # Format date to be more readable.
        if created_at != "Unknown"
          try
            date_part = split(created_at, "T")[1]
            created_at = date_part
          catch
            # Keep original if parsing fails.
          end
        end
        println(@sprintf("%-4d %-35s %-25s %-12s", i, model_id, display_name, created_at))
      else
        println(@sprintf("%-4d %-35s %-25s", i, model_id, display_name))
      end
    end

    println("\n💡 Usage Tips:")
    println("• Current default model: $(client.model)")
    println("• To change model: client.model = \"new-model-id\"")
    println("• Latest models generally perform better")

    # Highlight newest models.
    if length(models) > 0
      newest_models = models[1:min(3, length(models))]
      println("\n⭐ Recommended models:")
      for model in newest_models
        println("  • $(get(model, "display_name", "Unknown")) ($(get(model, "id", "Unknown")))")
      end
    end

  catch e
    println("❌ Error fetching models: $e")
    println("Please check your API key and internet connection.")
  end
end

"Get detailed information about a specific model."
function get_model_info(client::ClaudeClient, model_id::String)::Dict
  try
    models_response = list_models(client)
    models = models_response[:data]

    for model in models
      if get(model, "id", "") == model_id
        return model
      end
    end

    return nothing
  catch e
    println("❌ Error fetching model info: $e")
    return nothing
  end
end

end
