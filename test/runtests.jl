using ClaudeAPI
using Test

# Print available models using the API key in the environment.
client = ClaudeClient()

@testset "Choosing a model" begin
  # List all models.
  print_models(client)

  # Get detailed info including creation dates.
  print_models(client, detailed=true)

  # Check if a specific model exists.
  model_info = get_model_info(client, "claude-sonnet-4-20250514")
  if !isnothing(model_info)
    @test model_info isa Dict && collect(keys(model_info)) == [:id, :type, :created_at, :display_name]
    println("Found: $(model_info[:display_name])")
  end
end

@testset "Text based query" begin
  res = chat(client, "What is the capital of France?")
  @test occursin("Paris", res)
end

@testset "Querying with files" begin
  file = joinpath(pkgdir(ClaudeAPI), "test", "files", "arithmetic.txt")
  res = chat_with_files(client, "Answer the query in the attached file.", file)
  @test res == "21"
end
