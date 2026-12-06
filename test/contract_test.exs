defmodule GuardedStructTest.ContractTest do
  use ExUnit.Case, async: true

  alias GuardedStructTest.{CardClass, CardClasses, UntranslatedContract}

  defmodule Plain do
    use GuardedStruct

    guardedstruct do
      field :key, String.t()
    end
  end

  defp compile(source), do: Code.compile_string(source)

  describe "the contract module" do
    test "declares its callbacks, the optional ones and info/0" do
      callbacks = CardClass.behaviour_info(:callbacks)

      assert {:claims?, 1} in callbacks
      assert {:badge, 1} in callbacks
      assert {:info, 0} in callbacks
      assert CardClass.behaviour_info(:optional_callbacks) == [badge: 1]
    end

    test "stays a normal guardedstruct with its own builder" do
      assert {:error, _errors} = CardClass.builder(%{key: "x", label: "y", tone: :blue})
      assert GuardedStruct.Info.contract?(CardClass)
      refute GuardedStruct.Info.contract?(Plain)
      assert Enum.map(GuardedStruct.Info.callbacks(CardClass), & &1.name) == [:claims?, :badge]
      refute :claims? in GuardedStruct.Info.fields(CardClass)
    end
  end

  describe "a module that uses the contract" do
    test "is an implementation whose info/0 is the built struct" do
      behaviours = CardClasses.Plain.__info__(:attributes) |> Keyword.get_values(:behaviour)
      assert CardClass in List.flatten(behaviours)

      assert %CardClass{key: "plain", label: "Plain", tone: :slate, confirm: nil} =
               CardClasses.Plain.info()

      assert CardClasses.Plain.badge(%{}) == "new"
      assert CardClasses.Risk.claims?(%{risky: true})
    end

    test "nested sub_fields are built into their structs" do
      info = CardClasses.Risk.info()

      assert %CardClass.Confirm{title: "Approve this risky action?"} = info.confirm
      assert [%CardClass.Actions{event: "send"}, %CardClass.Actions{event: "skip"}] = info.actions
    end

    test "translates the translate: true fields in the caller's locale" do
      Gettext.with_locale(GuardedStructTest.Gettext, "de", fn ->
        info = CardClasses.Risk.info()

        assert info.label == "Riskante Aktion"
        assert info.confirm.title == "Diese riskante Aktion freigeben?"
        assert info.confirm.ok == "Ja, ausführen"
        assert Enum.map(info.actions, & &1.label) == ["Senden", "Not translated"]
        assert info.key == "risk"
      end)

      assert CardClasses.Risk.info().label == "Risky action"
    end

    test "a value the contract refuses fails the build at the use line" do
      error =
        assert_raise CompileError, fn ->
          compile("""
          defmodule GuardedStructTest.ContractTest.BadTone do
            use GuardedStructTest.CardClass, key: "bad", label: "Bad", tone: :blue
            def claims?(_facts), do: false
          end
          """)
        end

      assert error.description =~ "does not fit GuardedStructTest.CardClass"
      assert error.description =~ "tone"
      assert error.line == 2
    end

    test "a missing callback gets Elixir's behaviour warning" do
      output =
        ExUnit.CaptureIO.capture_io(:stderr, fn ->
          compile("""
          defmodule GuardedStructTest.ContractTest.NoClaims do
            use GuardedStructTest.CardClass, key: "none", label: "None", tone: :amber
          end
          """)
        end)

      assert output =~ "required by behaviour GuardedStructTest.CardClass"
      assert output =~ "claims?/1"
      refute output =~ "badge/1"
    end

    test "options must be a keyword list written in place" do
      assert_raise ArgumentError, ~r/keyword list written in place/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.Indirect do
          @opts [key: "k", label: "L", tone: :amber]
          use GuardedStructTest.CardClass, @opts
        end
        """)
      end
    end

    test "a contract without gettext returns the values as written" do
      [{runner, _binary}] =
        compile("""
        defmodule GuardedStructTest.ContractTest.Runner do
          use GuardedStructTest.UntranslatedContract, key: "runner"
          @impl true
          def run(_input), do: :ok
        end
        """)

      assert %UntranslatedContract{key: "runner"} = runner.info()
    end
  end

  describe "the DSL refuses" do
    test "using without a callback" do
      assert_raise Spark.Error.DslError, ~r/`using` works only in a contract/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.UsingNoCallback do
          use GuardedStruct
          guardedstruct using: {__MODULE__, :also} do
            field :key, String.t()
          end
        end
        """)
      end
    end

    test "translate without a callback" do
      assert_raise Spark.Error.DslError, ~r/`translate` works only in a contract/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.NoCallback do
          use GuardedStruct
          guardedstruct gettext: GuardedStructTest.Gettext do
            field :label, String.t(), translate: true
          end
        end
        """)
      end
    end

    test "translate without a gettext backend" do
      assert_raise Spark.Error.DslError, ~r/needs the block's `gettext:` backend/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.NoBackend do
          use GuardedStruct
          guardedstruct do
            sub_field :confirm, struct() do
              field :title, String.t(), translate: true
            end
            callback :run, [], :ok
          end
        end
        """)
      end
    end

    test "a callback named info" do
      assert_raise Spark.Error.DslError, ~r/`info\/0` is written by the contract/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.InfoCallback do
          use GuardedStruct
          guardedstruct do
            field :key, String.t()
            callback :info, [], map()
          end
        end
        """)
      end
    end

    test "the same callback twice" do
      assert_raise Spark.Error.DslError, ~r/callback `run` is declared twice/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.Twice do
          use GuardedStruct
          guardedstruct do
            field :key, String.t()
            callback :run, [a :: term()], :ok
            callback :run, [b :: term()], :ok
          end
        end
        """)
      end
    end

    test "a contract that moves its struct with module:" do
      assert_raise Spark.Error.DslError, ~r/cannot set `module:`/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.Moved do
          use GuardedStruct
          guardedstruct module: Inner do
            field :key, String.t()
            callback :run, [], :ok
          end
        end
        """)
      end
    end
  end

  describe "an Ash resource" do
    test "refuses a callback" do
      assert_raise Spark.Error.DslError, ~r/an Ash resource cannot be a contract/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.AshCallback do
          use Ash.Resource,
            domain: GuardedStructTest.Support.TestDomain,
            data_layer: Ash.DataLayer.Ets,
            extensions: [GuardedStruct.AshResource]

          guardedstruct do
            field :email, :string
            callback :run, [], :ok
          end

          attributes do
            uuid_primary_key :id
            attribute :email, :string, public?: true
          end
        end
        """)
      end
    end

    test "refuses translate" do
      assert_raise Spark.Error.DslError, ~r/`translate` works only in a contract/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractTest.AshTranslate do
          use Ash.Resource,
            domain: GuardedStructTest.Support.TestDomain,
            data_layer: Ash.DataLayer.Ets,
            extensions: [GuardedStruct.AshResource]

          guardedstruct gettext: GuardedStructTest.Gettext do
            field :email, :string, translate: true
          end

          attributes do
            uuid_primary_key :id
            attribute :email, :string, public?: true
          end
        end
        """)
      end
    end

    test "without contract parts it still builds through its actions" do
      assert {:ok, record} =
               GuardedStructTest.AshResources.Manual
               |> Ash.Changeset.for_create(:create, %{email: "  A@B.COM ", nickname: "n"})
               |> Ash.create()

      assert record.email == "a@b.com"
      refute GuardedStruct.Info.contract?(GuardedStructTest.AshResources.Manual)
    end
  end

  describe "values, fragments and conditional fields" do
    test "a contract's using function adds its code to every implementing module" do
      assert GuardedStructTest.Actions.Echo.action_name() == "action_echo"
      assert GuardedStructTest.Actions.Echo.info().key == "echo"
      assert GuardedStructTest.Actions.Echo.run(%{a: 1}) == %{a: 1}
    end

    test "__contract_values__/0 is the built struct, untranslated, in any locale" do
      Gettext.with_locale(GuardedStructTest.Gettext, "de", fn ->
        assert CardClasses.Risk.__contract_values__().label == "Risky action"
        assert CardClasses.Risk.info().label == "Riskante Aktion"
      end)
    end

    test "a fragment's fields and gettext backend join the contract" do
      assert Enum.sort(GuardedStruct.Info.fields(GuardedStructTest.TemplateContract)) == [
               :key,
               :label,
               :needs
             ]

      assert {:error, _errors} = GuardedStructTest.TemplateContract.builder(%{label: "x"})
      assert GuardedStruct.Info.contract?(GuardedStructTest.TemplateContract)
    end

    test "each conditional_field branch builds its own struct, and its text is translated" do
      Gettext.with_locale(GuardedStructTest.Gettext, "de", fn ->
        [connection, extension] = GuardedStructTest.Templates.Post.info().needs

        assert %{kind: :connection, name: "Senden", connection_kind: "bearer"} = connection
        assert %{kind: :extension, name: "Ja, ausführen", app: :mishka_blog} = extension
        refute Map.has_key?(connection, :app)
      end)
    end

    test "a wrong branch fails the build" do
      assert_raise CompileError, ~r/does not fit/, fn ->
        compile("""
        defmodule GuardedStructTest.ContractMoreTest.BadNeed do
          use GuardedStructTest.TemplateContract,
            key: "bad", label: "Bad", needs: [%{kind: :connection, name: "No kind"}]
          def draft, do: %{}
        end
        """)
      end
    end

    test "info/0 is overridable and super/0 gives the translated values" do
      Gettext.with_locale(GuardedStructTest.Gettext, "de", fn ->
        assert %{key: "post!", label: "Riskante Aktion"} = GuardedStructTest.Templates.Post.info()
      end)
    end
  end
end
