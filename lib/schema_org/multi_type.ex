defmodule SchemaOrg.MultiType do
  @moduledoc """
  A node with several Schema.org types, such as `"@type": ["HotelRoom", "Product"]`.

  Build one with `SchemaOrg.multi_type/1`, which checks the parts, and use it anywhere a
  type struct is accepted.
  """

  @enforce_keys [:parts]
  defstruct [:parts]

  @type t :: %__MODULE__{parts: [struct(), ...]}
end
