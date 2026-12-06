defmodule GuardedStruct.Dsl do
  @moduledoc false

  @field_doc [
    type: {:or, [:string, {:literal, false}]},
    doc:
      "What the field holds, in Markdown. It is the field's row text in the table of the " <>
        "module's `t()` type docs. `false` leaves the field out of that table."
  ]

  @field %Spark.Dsl.Entity{
    name: :field,
    target: GuardedStruct.Dsl.Field,
    args: [:name, :type],
    schema: [
      name: [type: :any, required: true],
      type: [type: :quoted, required: true],
      enforce: [type: :boolean],
      default: [type: :quoted],
      derives: [type: :string],
      derive: [type: :string],
      validator: [type: {:tuple, [:atom, :atom]}],
      auto: [
        type:
          {:or,
           [
             {:tuple, [:atom, :atom]},
             {:tuple, [:atom, :atom, :any]}
           ]}
      ],
      from: [type: :string],
      on: [type: :string],
      domain: [type: :string],
      struct: [type: :atom],
      structs: [type: {:or, [:atom, :boolean]}],
      hint: [type: :string],
      priority: [type: :boolean],
      translate: [
        type: :boolean,
        doc:
          "The field holds text a person reads. In a contract (a block with a `callback`), " <>
            "a literal string given for it is marked for extraction with the block's " <>
            "`gettext` backend, and `info/0` returns it translated at call time."
      ],
      doc: @field_doc
    ]
  }

  @callback_entity %Spark.Dsl.Entity{
    name: :callback,
    target: GuardedStruct.Dsl.Callback,
    describe: """
    A function every module that uses this one must define. A block with at least one
    `callback` is a contract: the module gets the `@callback`s, an `info/0` callback, and a
    `__using__/1` that builds the using module's values with `builder/1` when that module
    compiles, so a wrong value fails the build. A contract is a plain module: an Ash resource
    refuses `callback` and `translate`.
    """,
    examples: [
      "callback :claims?, [facts :: map()], boolean()",
      "callback :unmet, [counts :: map(), options :: map()], :succeeded | :failed, optional: true"
    ],
    args: [:name, :args, :returns],
    schema: [
      name: [type: :atom, required: true, doc: "The function's name."],
      args: [
        type: :quoted,
        required: true,
        doc: "The argument types, as a list of typespecs (`[facts :: map()]`); `[]` for none."
      ],
      returns: [type: :quoted, required: true, doc: "The typespec of what it returns."],
      optional: [
        type: :boolean,
        default: false,
        doc: "Listed in `@optional_callbacks`: a using module may leave it out."
      ],
      doc: [type: :string, doc: "The callback's `@doc`."]
    ]
  }

  @virtual_field %Spark.Dsl.Entity{
    name: :virtual_field,
    target: GuardedStruct.Dsl.VirtualField,
    args: [:name, :type],
    schema: [
      name: [type: :any, required: true],
      type: [type: :quoted, required: true],
      enforce: [type: :boolean],
      default: [type: :quoted],
      derives: [type: :string],
      derive: [type: :string],
      validator: [type: {:tuple, [:atom, :atom]}],
      auto: [
        type:
          {:or,
           [
             {:tuple, [:atom, :atom]},
             {:tuple, [:atom, :atom, :any]}
           ]}
      ],
      from: [type: :string],
      on: [type: :string],
      domain: [type: :string],
      hint: [type: :string],
      doc: @field_doc
    ]
  }

  @dynamic_field %Spark.Dsl.Entity{
    name: :dynamic_field,
    target: GuardedStruct.Dsl.Field,
    args: [:name],
    # Marks every `dynamic_field` entry distinct from a regular `field`.
    # The runtime uses this to skip recursive atom-conversion of the value.
    auto_set_fields: [__dynamic__: true],
    schema: [
      name: [type: :any, required: true],
      type: [type: :quoted, default: quote(do: map())],
      enforce: [type: :boolean],
      default: [type: :quoted, default: %{}],
      derives: [type: :string, default: "validate(map)"],
      derive: [type: :string],
      validator: [type: {:tuple, [:atom, :atom]}],
      auto: [
        type:
          {:or,
           [
             {:tuple, [:atom, :atom]},
             {:tuple, [:atom, :atom, :any]}
           ]}
      ],
      from: [type: :string],
      on: [type: :string],
      domain: [type: :string],
      hint: [type: :string],
      doc: @field_doc
    ]
  }

  @sub_field_base %Spark.Dsl.Entity{
    name: :sub_field,
    target: GuardedStruct.Dsl.SubField,
    args: [:name, :type],
    schema: [
      name: [type: :atom, required: true],
      type: [type: :quoted, required: true],
      enforce: [type: :boolean],
      default: [type: :quoted],
      derives: [type: :string],
      derive: [type: :string],
      validator: [type: {:tuple, [:atom, :atom]}],
      auto: [
        type:
          {:or,
           [
             {:tuple, [:atom, :atom]},
             {:tuple, [:atom, :atom, :any]}
           ]}
      ],
      from: [type: :string],
      on: [type: :string],
      domain: [type: :string],
      struct: [type: :atom],
      structs: [type: {:or, [:atom, :boolean]}],
      hint: [type: :string],
      priority: [type: :boolean],
      error: [type: :boolean],
      authorized_fields: [type: :boolean],
      main_validator: [
        type: {:tuple, [:atom, :atom]},
        doc:
          "A `{Module, :function}` called with the sub_field's validated attributes, " <>
            "like the section option. A `main_validator/1` defined in the parent module " <>
            "does not run for a sub_field."
      ],
      doc: [
        type: {:or, [:string, {:literal, false}]},
        doc:
          "The `@moduledoc` of the module this sub_field generates, so the module has its own " <>
            "page in the docs, and the field's row text in the parent's `t()` table. `false` " <>
            "hides the module from the docs (`@moduledoc false`). When it is not set, the " <>
            "module has no `@moduledoc`. A sub_field without a `do` block uses your own " <>
            "module of that name, and `doc:` is only the row text."
      ]
    ],
    recursive_as: :sub_fields,
    entities: [
      fields: [@field],
      sub_fields: [],
      conditional_fields: []
    ]
  }

  @conditional_field_base %Spark.Dsl.Entity{
    name: :conditional_field,
    target: GuardedStruct.Dsl.ConditionalField,
    args: [:name, :type],
    schema: [
      name: [type: :atom, required: true],
      type: [type: :quoted, required: true],
      enforce: [type: :boolean],
      default: [type: :quoted],
      derives: [type: :string],
      derive: [type: :string],
      validator: [type: {:tuple, [:atom, :atom]}],
      auto: [
        type:
          {:or,
           [
             {:tuple, [:atom, :atom]},
             {:tuple, [:atom, :atom, :any]}
           ]}
      ],
      from: [type: :string],
      on: [type: :string],
      domain: [type: :string],
      struct: [type: :atom],
      structs: [type: {:or, [:atom, :boolean]}],
      hint: [type: :string],
      priority: [type: :boolean],
      doc: @field_doc
    ],
    recursive_as: :conditional_fields,
    entities: [
      fields: [@field],
      sub_fields: [@sub_field_base],
      conditional_fields: []
    ]
  }

  @sub_field %{
    @sub_field_base
    | entities:
        @sub_field_base.entities
        |> Keyword.put(:sub_fields, [@sub_field_base])
        |> Keyword.put(:conditional_fields, [@conditional_field_base])
  }

  @conditional_field %{
    @conditional_field_base
    | entities:
        @conditional_field_base.entities
        |> Keyword.put(:conditional_fields, [@conditional_field_base])
        |> Keyword.put(:sub_fields, [@sub_field])
  }

  @section %Spark.Dsl.Section{
    name: :guardedstruct,
    schema: [
      enforce: [type: :boolean, default: false],
      opaque: [type: :boolean, default: false],
      module: [type: :quoted],
      error: [type: :boolean, default: false],
      authorized_fields: [type: :boolean, default: false],
      main_validator: [
        type: {:tuple, [:atom, :atom]},
        doc:
          "A `{Module, :function}` called with the attributes once every field has passed " <>
            "its validator; it returns `{:ok, attrs}` or `{:error, errors}`. When it is not " <>
            "set, a `main_validator/1` defined in the module is called instead."
      ],
      validate_derive: [
        type: {:or, [:atom, {:list, :atom}]},
        doc:
          "A module, or a list of modules, whose `validate/3` serves the `validate(...)` ops " <>
            "the built-in ones and the derive extensions do not know. They are tried before " <>
            "the `:validate_derive` application config, which still serves the ops they do " <>
            "not handle."
      ],
      sanitize_derive: [
        type: {:or, [:atom, {:list, :atom}]},
        doc:
          "A module, or a list of modules, whose `sanitize/2` serves the `sanitize(...)` ops " <>
            "the built-in ones and the derive extensions do not know. They are tried before " <>
            "the `:sanitize_derive` application config, which still serves the ops they do " <>
            "not handle. A module hands an op on by returning `nil` or by having no matching " <>
            "`sanitize/2` clause. An op no module serves raises `ArgumentError`, and a module " <>
            "that raises fails the field with a `:sanitize` error."
      ],
      gettext: [
        type: :atom,
        doc:
          "The Gettext backend that translates the `translate: true` fields of a contract. " <>
            "The using module's strings are extracted to it, in its default domain."
      ],
      using: [
        type: {:tuple, [:atom, :atom]},
        doc:
          "`{module, function}` of a contract: the function is given the `use` options as " <>
            "written (a keyword list) and returns the quoted code every implementing module " <>
            "also gets, such as `use Jido.Action, name: ...`."
      ],
      json: [
        type: :boolean,
        default: false,
        doc:
          "When `true`, derives a JSON encoder. Uses `Jason.Encoder` if " <>
            "`:jason` is in the user's deps; otherwise falls back to the " <>
            "built-in `JSON.Encoder` on Elixir 1.18+. No-op if neither is " <>
            "available."
      ],
      auto_wire: [
        type: :boolean,
        default: false,
        doc:
          "Only effective inside the `GuardedStruct.AshResource` extension. " <>
            "When `true`, injects `GuardedStruct.AshResource.Change` into the " <>
            "resource's top-level `changes` section so every `:create` and " <>
            "`:update` action automatically runs the GuardedStruct pipeline. " <>
            "Equivalent to writing `changes do change GuardedStruct.AshResource.Change end` " <>
            "by hand. No-op outside the Ash extension."
      ]
    ],
    entities: [
      @field,
      @virtual_field,
      @dynamic_field,
      @sub_field,
      @conditional_field,
      @callback_entity
    ]
  }

  use Spark.Dsl.Extension,
    sections: [@section],
    transformers: [
      GuardedStruct.Transformers.ParseDerive,
      GuardedStruct.Transformers.ParseCoreKeys,
      GuardedStruct.Transformers.GenerateSubFieldModules,
      GuardedStruct.Transformers.GenerateBuilder,
      GuardedStruct.Transformers.GenerateContract
    ],
    verifiers: [
      GuardedStruct.Verifiers.VerifyValidatorMFA,
      GuardedStruct.Verifiers.VerifyAutoMFA,
      GuardedStruct.Verifiers.VerifyNoStructCycles,
      GuardedStruct.Verifiers.VerifySubFieldModules
    ]
end
