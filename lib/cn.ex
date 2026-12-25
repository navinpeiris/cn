defmodule Cn do
  @moduledoc """
  Joins conditional class names and resolves Tailwind CSS conflicts, so the last class wins.

      iex> Cn.cn(["px-2 py-1 bg-red-500", "p-3 bg-blue-500"])
      "p-3 bg-blue-500"

  Import it once, in the `html_helpers/0` of a Phoenix app's web module, and call `cn/1` in every
  component and template:

      import Cn, only: [cn: 1]

      attr :class, :any, default: nil
      attr :active, :boolean, default: false
      slot :inner_block, required: true

      def badge(assigns) do
        ~H\"""
        <span class={cn(["rounded-md px-2 py-1 text-sm", @active && "bg-primary", @class])}>
          {render_slot(@inner_block)}
        </span>
        \"""
      end

  Output matches [tailwind-merge](https://github.com/dcastil/tailwind-merge) for Tailwind CSS v4.

  ## Custom themes

  If your theme adds names Tailwind doesn't ship, such as `--shadow-panel`, define your own
  module, point it at your stylesheet, and import it instead of `Cn`:

      defmodule MyAppWeb.ClassNames do
        use Cn, css: "assets/css/app.css"
      end

      import MyAppWeb.ClassNames, only: [cn: 1]

      cn("shadow-panel shadow-sm")
      #=> "shadow-sm"

  See `Cn.Config` for every option.
  """

  @type class_value ::
          String.t() | atom() | {class_value(), as_boolean(term())} | [class_value()]

  {tables, []} = Cn.Config.build([])
  @tables tables

  @doc """
  Joins `classes` and removes every Tailwind class that a later one overrides.

  `nil`, booleans and empty strings are skipped, lists can be nested, and `{class, condition}`
  keeps the class only when the condition is truthy. Classes that aren't Tailwind utilities are
  kept as they are. Results are cached.

      iex> Cn.cn("px-2 px-4")
      "px-4"

      iex> Cn.cn(["p-2", nil, ["hover:p-2", false && "hidden"], "hover:p-4"])
      "p-2 hover:p-4"

      iex> Cn.cn(["flex", hidden: true, underline: false])
      "hidden"
  """
  @spec cn(class_value()) :: String.t()
  def cn(classes), do: Cn.Engine.cn(classes, @tables)

  @doc """
  Joins `classes` without resolving conflicts.

      iex> Cn.join(["px-2", nil, ["px-4", {"flex", true}]])
      "px-2 px-4 flex"
  """
  @spec join(class_value()) :: String.t()
  defdelegate join(classes), to: Cn.Engine

  @doc """
  Defines a `cn/1` that merges with a custom configuration. See `Cn.Config` for the options.
  """
  defmacro __using__(options) do
    quote do
      {tables, css_files} = Cn.Config.build(unquote(options))
      for file <- css_files, do: @external_resource(file)
      @cn_tables tables

      @doc """
      Joins `classes` and removes every Tailwind class that a later one overrides. See `Cn.cn/1`.
      """
      @spec cn(Cn.class_value()) :: String.t()
      def cn(classes), do: Cn.Engine.cn(classes, @cn_tables)
    end
  end
end
