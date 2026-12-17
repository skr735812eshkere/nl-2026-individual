defmodule Rectangles do
  def intersects?({a, b, c, d}, {e, f, g, h}) do
    max(a, e) < min(c, g) and max(b, f) < min(d, h)
  end

  def pairs(rectangles, i) do
    n = tuple_size(rectangles)
    if i + 1 >= n do
      []
    else
      for j <- (i + 1)..(n - 1),
          intersects?(elem(rectangles, i), elem(rectangles, j)), do: {i + 1, j + 1}
    end
  end

  def main([path]) do
    rectangles = File.read!(path)
    |> String.split("\n", trim: true)
    |> Enum.reject(&(String.trim(&1) == ""))
    |> Enum.map(fn line ->
      [x1, y1, x2, y2] = line |> String.split() |> Enum.map(&String.to_integer/1)
      if x1 >= x2 or y1 >= y2, do: raise("Invalid rectangle")
      {x1, y1, x2, y2}
    end)
    |> List.to_tuple()

    n = tuple_size(rectangles)
    indices = if n == 0, do: [], else: 0..(n - 1)
    {sequential_time, sequential} = :timer.tc(fn ->
      Enum.flat_map(indices, &pairs(rectangles, &1))
    end)
    {parallel_time, parallel} = :timer.tc(fn ->
      indices
      |> Task.async_stream(&pairs(rectangles, &1), max_concurrency: System.schedulers_online(), timeout: :infinity)
      |> Enum.flat_map(fn {:ok, result} -> result end)
    end)

    Enum.each(parallel, fn {i, j} -> IO.puts("#{i} #{j}") end)
    IO.puts("Pairs: #{length(parallel)}")
    IO.puts("Equal: #{sequential == parallel}")
    IO.puts("Sequential: #{sequential_time} us")
    IO.puts("Parallel: #{parallel_time} us")
  end

  def main(_), do: raise("Usage: elixir main.exs rectangles.txt")
end

Rectangles.main(System.argv())
