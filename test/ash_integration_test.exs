defmodule GuardedStructTest.AshIntegrationTest do
  use ExUnit.Case, async: false

  @moduletag capture_log: true

  import ExUnit.CaptureIO

  require Ash.Expr
  require Ash.Query

  alias GuardedStructTest.AshResources.{
    AtomicEligibleUser,
    AtomicWithCounter,
    UserAuto,
    UserManual,
    WithAshChange,
    WithDomainRule,
    WithListSubField,
    WithNestedDefaults,
    WithSectionRules,
    WithSubField
  }

  alias Ash.Error.Changes.InvalidAttribute

  describe "sanitize end-to-end through Ash.create/1" do
    test "trim + downcase normalize an email before insert (manual wiring)" do
      {:ok, user} =
        UserManual
        |> Ash.Changeset.for_create(:create, %{email: "  Alice@Example.COM  "})
        |> Ash.create()

      assert user.email == "alice@example.com"
    end

    test "trim + downcase normalize via auto-wired resource" do
      {:ok, user} =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "  Bob@X.IO  "})
        |> Ash.create()

      assert user.email == "bob@x.io"
    end

    test "trim runs on nickname too" do
      {:ok, user} =
        UserManual
        |> Ash.Changeset.for_create(:create, %{email: "ok@x.com", nickname: "  jay  "})
        |> Ash.create()

      assert user.nickname == "jay"
    end
  end

  describe "validation errors block Ash.create/1" do
    test "invalid email format → Ash.Error.Invalid" do
      assert {:error, %Ash.Error.Invalid{} = err} =
               UserManual
               |> Ash.Changeset.for_create(:create, %{email: "not-an-email"})
               |> Ash.create()

      assert inspect(err) =~ "email"
    end

    test "nickname too long → invalid" do
      assert {:error, _} =
               UserManual
               |> Ash.Changeset.for_create(:create, %{
                 email: "ok@x.com",
                 nickname: String.duplicate("a", 50)
               })
               |> Ash.create()
    end

    test "missing required Ash attribute → Ash blocks before our change fires" do
      assert {:error, %Ash.Error.Invalid{}} =
               UserManual
               |> Ash.Changeset.for_create(:create, %{})
               |> Ash.create()
    end

    test "auto-wired resource rejects bad input identically" do
      assert {:error, %Ash.Error.Invalid{}} =
               UserAuto
               |> Ash.Changeset.for_create(:create, %{email: "bad"})
               |> Ash.create()
    end
  end

  describe "manual vs auto wiring parity" do
    test "same input produces same persisted result" do
      input = %{email: "  Carol@Z.IO  ", nickname: "  c  "}

      {:ok, manual} =
        UserManual |> Ash.Changeset.for_create(:create, input) |> Ash.create()

      {:ok, auto} =
        UserAuto |> Ash.Changeset.for_create(:create, input) |> Ash.create()

      assert manual.email == auto.email
      assert manual.nickname == auto.nickname
    end

    test "both register the GuardedStruct change in Ash.Resource.Info.changes/1" do
      assert [{GuardedStruct.AshResource.Change, []}] =
               UserManual |> Ash.Resource.Info.changes() |> Enum.map(& &1.change)

      assert [{GuardedStruct.AshResource.Change, []}] =
               UserAuto |> Ash.Resource.Info.changes() |> Enum.map(& &1.change)
    end
  end

  describe "sub_field cascade lands in :map attribute" do
    test "single-level sub_field stored as plain map (not struct)" do
      {:ok, user} =
        WithSubField
        |> Ash.Changeset.for_create(:create, %{
          email: "x@y.com",
          profile: %{name: "Alice", bio: "Hi"}
        })
        |> Ash.create()

      # A plain map with atom keys: a struct would not be equal to it.
      assert user.profile == %{name: "Alice", bio: "Hi", address: nil}
    end

    test "3-deep nested sub_field returns maps at every level" do
      {:ok, user} =
        WithSubField
        |> Ash.Changeset.for_create(:create, %{
          email: "x@y.com",
          profile: %{
            name: "Alice",
            address: %{
              city: "Berlin",
              geo: %{lat: 52.5, lng: 13.4}
            }
          }
        })
        |> Ash.create()

      # Plain maps at every level: a struct would not be equal to them.
      assert user.profile == %{
               name: "Alice",
               bio: nil,
               address: %{city: "Berlin", geo: %{lat: 52.5, lng: 13.4}}
             }
    end

    test "list-of-sub_field stored as list of maps" do
      {:ok, post} =
        WithListSubField
        |> Ash.Changeset.for_create(:create, %{
          name: "Post",
          tags: [
            %{label: "  Elixir  ", score: 10},
            %{label: "  Phoenix  ", score: 8}
          ]
        })
        |> Ash.create()

      # A list of plain maps, each sanitized: a struct would not be equal to them.
      assert post.tags == [%{label: "elixir", score: 10}, %{label: "phoenix", score: 8}]
    end
  end

  describe "update actions" do
    test "update sanitizes the new value just like create" do
      {:ok, user} =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "first@x.com"})
        |> Ash.create()

      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update, %{email: "  Second@X.COM  "})
        |> Ash.update()

      assert updated.email == "second@x.com"
    end

    test "update with invalid email fails" do
      {:ok, user} =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "first@x.com"})
        |> Ash.create()

      assert {:error, _} =
               user
               |> Ash.Changeset.for_update(:update, %{email: "not-an-email"})
               |> Ash.update()
    end
  end

  describe "composition with Ash's native changes" do
    test "both our change and Ash's own change run successfully" do
      {:ok, user} =
        WithAshChange
        |> Ash.Changeset.for_create(:create, %{email: "  John@Example.COM  "})
        |> Ash.create()

      assert user.email == "john@example.com"
      # Slug derived from email — order between our change and Ash's
      # depends on Ash's internal scheduling; both forms are acceptable.
      assert user.slug in ["john", "John"]
    end
  end

  describe "direct __guarded_change__/1 API on real Ash resources" do
    test "callable outside Ash changeset machinery" do
      assert {:ok, %{email: "alice@x.io"}} =
               UserManual.__guarded_change__(%{email: "  ALICE@x.io  "})
    end

    test "returns plain map (no struct wrapper) on real Ash resource" do
      # Plain maps at every level: a struct would not be equal to them.
      assert WithSubField.__guarded_change__(%{
               email: "a@b.com",
               profile: %{name: "Z", address: %{city: "Paris"}}
             }) ==
               {:ok,
                %{
                  email: "a@b.com",
                  profile: %{name: "Z", bio: nil, address: %{city: "Paris", geo: nil}}
                }}
    end

    test "errors surface as the same shape as standalone" do
      assert {:error, [%{field: :email, action: :email_r}]} =
               UserManual.__guarded_change__(%{email: "bad"})
    end
  end

  describe "error shape and Ash error wrapping" do
    test "changeset.errors after a failed create is non-empty" do
      changeset =
        Ash.Changeset.for_create(UserManual, :create, %{email: "definitely-not-an-email"})

      refute changeset.valid?
      assert [%InvalidAttribute{field: :email, vars: [validation: :email_r]}] = changeset.errors
    end

    test "Ash.create on invalid changeset returns Ash.Error.Invalid" do
      assert {:error,
              %Ash.Error.Invalid{
                errors: [%InvalidAttribute{field: :email, vars: [validation: :email_r]}]
              }} =
               UserManual
               |> Ash.Changeset.for_create(:create, %{email: "bad"})
               |> Ash.create()
    end

    test "successful Ash.create returns a struct of the resource type" do
      {:ok, user} =
        UserManual
        |> Ash.Changeset.for_create(:create, %{email: "ok@x.com"})
        |> Ash.create()

      assert %UserManual{email: "ok@x.com"} = user
    end
  end

  describe "bulk_create end-to-end" do
    test "bulk_create runs the GuardedStruct pipeline on every input" do
      input = [
        %{email: "  Alice@Bulk.io  "},
        %{email: "  Bob@Bulk.com  "},
        %{email: "  Carol@Bulk.dev  "}
      ]

      result =
        Ash.bulk_create(input, UserAuto, :create,
          return_records?: true,
          return_errors?: true
        )

      assert result.status == :success
      assert length(result.records) == 3

      emails = Enum.map(result.records, & &1.email) |> Enum.sort()
      assert emails == ["alice@bulk.io", "bob@bulk.com", "carol@bulk.dev"]
    end

    test "bulk_create with one invalid input — errors are partitioned per element" do
      input = [
        %{email: "ok@x.com"},
        %{email: "not-an-email"},
        %{email: "  Also@OK.com  "}
      ]

      result =
        Ash.bulk_create(input, UserAuto, :create,
          return_records?: true,
          return_errors?: true,
          stop_on_error?: false
        )

      # Two succeed, one fails.
      assert length(result.records) == 2
      assert length(result.errors) == 1

      sanitized_emails = Enum.map(result.records, & &1.email) |> Enum.sort()
      assert sanitized_emails == ["also@ok.com", "ok@x.com"]
    end

    test "bulk_create cascades into sub_field maps for every row" do
      input = [
        %{email: "a@x.com", profile: %{name: "Alice", bio: "Hi"}},
        %{email: "b@x.com", profile: %{name: "Bob", bio: "Hey"}}
      ]

      result =
        Ash.bulk_create(input, WithSubField, :create,
          return_records?: true,
          return_errors?: true
        )

      assert result.status == :success
      assert length(result.records) == 2

      profiles = Enum.map(result.records, & &1.profile)
      assert Enum.all?(profiles, &is_map/1)
      refute Enum.any?(profiles, &is_struct/1)
    end
  end

  describe "bulk_update end-to-end" do
    test "bulk_update via a stream sanitizes the new value on each row" do
      # Create three users first.
      %{status: :success} =
        Ash.bulk_create(
          [
            %{email: "u1@bulk-up.com"},
            %{email: "u2@bulk-up.com"},
            %{email: "u3@bulk-up.com"}
          ],
          UserAuto,
          :create,
          return_records?: false,
          return_errors?: true
        )

      result =
        UserAuto
        |> Ash.bulk_update(:update, %{email: "  Updated@X.COM  "},
          return_records?: true,
          return_errors?: true,
          stop_on_error?: false,
          strategy: :stream
        )

      assert result.status == :success
      assert length(result.records) == 3

      # Every email passed through our sanitize: trim + downcase
      assert Enum.all?(result.records, fn r -> r.email == "updated@x.com" end)
    end
  end

  describe "atomic mode — Zach's pattern (atomic/3 runs pipeline in Elixir, force_change result back)" do
    test "Change.atomic?/0 returns true — Ash sees us as atomic-compatible" do
      assert GuardedStruct.AshResource.Change.atomic?() == true
    end

    test "Change exports atomic/3" do
      # `__info__/1` loads the module, so the check doesn't depend on test order/seed.
      assert {:atomic, 3} in GuardedStruct.AshResource.Change.__info__(:functions)
    end

    test "atomic/3 with a plain attribute value: returns {:atomic, sanitized_map}" do
      changeset =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "ok@x.com"})
        |> Map.put(:attributes, %{email: "  Alice@X.IO  "})

      assert {:atomic, atomic_map} =
               GuardedStruct.AshResource.Change.atomic(changeset, [], %{})

      assert atomic_map.email == "alice@x.io"
    end

    test "atomic/3 with an Ash.Expr in changeset.atomics: bails with :not_atomic" do
      changeset =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "x@y.com"})
        |> Map.put(:attributes, %{})
        |> Map.put(:atomics, email: Ash.Expr.expr(fragment("lower(?)", "X@Y.COM")))

      result = GuardedStruct.AshResource.Change.atomic(changeset, [], %{})
      assert {:not_atomic, reason} = result
      assert reason =~ "Ash.Expr"
    end

    test "atomic/3 with no attributes being changed: passes through" do
      changeset =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "ok@x.com"})
        |> Map.put(:attributes, %{})
        |> Map.put(:atomics, [])

      assert :ok = GuardedStruct.AshResource.Change.atomic(changeset, [], %{})
    end

    test "an action with require_atomic? true + our Change now compiles cleanly" do
      suffix = :erlang.unique_integer([:positive])

      src = """
      defmodule TestAtomicWorks#{suffix} do
        use Ash.Resource,
          domain: GuardedStructTest.Support.TestDomain,
          data_layer: Ash.DataLayer.Ets,
          extensions: [GuardedStruct.AshResource]

        ets do
          private? true
        end

        guardedstruct do
          field :email, :string, derives: "sanitize(trim, downcase) validate(email_r)"
        end

        attributes do
          uuid_primary_key :id
          attribute :email, :string, allow_nil?: false, public?: true
        end

        actions do
          defaults [:read, :destroy]
          create :create, accept: [:email]

          update :update do
            accept [:email]
            require_atomic? true
          end
        end

        changes do
          change GuardedStruct.AshResource.Change
        end
      end
      """

      output = capture_io(:stderr, fn -> Code.compile_string(src) end)

      refute output =~ "cannot be done atomically"
    end
  end

  describe "persistence — read after write" do
    test "reading back via Ash.get/2 returns the sanitized email" do
      {:ok, created} =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "  Dean@X.COM  "})
        |> Ash.create()

      {:ok, fetched} = Ash.get(UserAuto, created.id)

      assert fetched.email == "dean@x.com"
      assert fetched.id == created.id
    end

    test "destroy works on a guarded-validated record" do
      {:ok, user} =
        UserAuto
        |> Ash.Changeset.for_create(:create, %{email: "z@z.com"})
        |> Ash.create()

      assert :ok = Ash.destroy(user)
      assert {:error, _} = Ash.get(UserAuto, user.id)
    end
  end

  describe "real Ash resource — validation surface end-to-end" do
    test "resource compiles cleanly" do
      assert AtomicEligibleUser.__guarded_information__().keys ==
               [:email, :username, :age, :role, :tenant_id, :country_code, :status]
    end

    test "sanitize runs end-to-end through create" do
      {:ok, user} =
        AtomicEligibleUser
        |> Ash.Changeset.for_create(:create, valid_atomic_input(%{email: "  Alice@X.IO  "}))
        |> Ash.create()

      assert user.email == "alice@x.io"
    end

    test "all atomic-safe validate ops accept good input" do
      {:ok, user} =
        AtomicEligibleUser
        |> Ash.Changeset.for_create(:create,
          email: "valid@x.com",
          username: "alice",
          age: 30,
          role: "admin",
          tenant_id: "11111111-2222-3333-4444-555555555555",
          country_code: "de",
          status: "active"
        )
        |> Ash.create()

      assert user.email == "valid@x.com"
      assert user.username == "alice"
      assert user.age == 30
      assert user.role == "admin"
      assert user.country_code == "de"
      assert user.status == "active"
    end

    test "validate(email_r) rejects malformed email" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{email: "not-an-email"}))
               |> Ash.create()
    end

    test "validate(min_len) on integer rejects below-range value" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{age: -5}))
               |> Ash.create()
    end

    test "validate(max_len) on integer rejects above-range value" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{age: 200}))
               |> Ash.create()
    end

    test "validate(enum) rejects out-of-set role" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{role: "superuser"}))
               |> Ash.create()
    end

    test "validate(uuid) rejects malformed tenant_id" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(
                 :create,
                 valid_atomic_input(%{tenant_id: "not-a-uuid"})
               )
               |> Ash.create()
    end

    test "validate(max_len) rejects wrong-length country code" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{country_code: "deu"}))
               |> Ash.create()
    end

    test "sanitize(downcase) normalizes country code casing" do
      {:ok, user} =
        AtomicEligibleUser
        |> Ash.Changeset.for_create(:create, valid_atomic_input(%{country_code: "DE"}))
        |> Ash.create()

      assert user.country_code == "de"
    end

    test "validate(min_len) on string rejects too-short username" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create, valid_atomic_input(%{username: "ab"}))
               |> Ash.create()
    end

    test "validate(max_len) on string rejects too-long username" do
      assert {:error, _} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(
                 :create,
                 valid_atomic_input(%{username: String.duplicate("a", 30)})
               )
               |> Ash.create()
    end

    test "field with default accepts being omitted" do
      {:ok, user} =
        AtomicEligibleUser
        |> Ash.Changeset.for_create(:create, valid_atomic_input(%{status: nil}))
        |> Ash.create()

      assert %AtomicEligibleUser{email: "default@x.com", status: nil} = user
      assert {:ok, %AtomicEligibleUser{status: nil}} = Ash.get(AtomicEligibleUser, user.id)
    end

    test "multiple errors are aggregated, not short-circuited" do
      assert {:error, %Ash.Error.Invalid{errors: errs}} =
               AtomicEligibleUser
               |> Ash.Changeset.for_create(:create,
                 email: "bad-email",
                 username: "x",
                 age: 500,
                 role: "nope",
                 tenant_id: "not-uuid",
                 country_code: "lower",
                 status: "active"
               )
               |> Ash.create()

      assert errs |> Enum.map(& &1.field) |> Enum.sort() ==
               [:age, :country_code, :email, :role, :tenant_id, :username]
    end

    test "direct __guarded_change__/1 still works" do
      input = %{
        email: "  Bob@Y.com  ",
        username: "bob",
        age: 25,
        role: "user",
        tenant_id: "11111111-2222-3333-4444-555555555555",
        country_code: "FR",
        status: "active"
      }

      assert {:ok, attrs} = AtomicEligibleUser.__guarded_change__(input)
      assert attrs.email == "bob@y.com"
      assert attrs.username == "bob"
    end

    test "auto-wire injected the GuardedStruct change" do
      assert [{GuardedStruct.AshResource.Change, []}] =
               AtomicEligibleUser |> Ash.Resource.Info.changes() |> Enum.map(& &1.change)
    end

    test "update action sanitizes the new value" do
      {:ok, user} =
        AtomicEligibleUser
        |> Ash.Changeset.for_create(:create, valid_atomic_input())
        |> Ash.create()

      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update, %{email: "  New@Email.COM  "})
        |> Ash.update()

      assert updated.email == "new@email.com"
    end
  end

  describe "atomic mode — Ash.Expr handling (the 3 options)" do
    test "Option A — expr on a guardedstruct field via require_atomic? false action: falls back, succeeds" do
      {:ok, user} =
        AtomicWithCounter
        |> Ash.Changeset.for_create(:create, %{email: "a@x.io", login_count: 5})
        |> Ash.create()

      # On the :update_imperative action (require_atomic? false), atomic/3
      # bails with {:not_atomic, ...} and Ash falls back to change/3.
      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update_imperative)
        |> Ash.Changeset.atomic_update(:login_count, Ash.Expr.expr(login_count + 1))
        |> Ash.update()

      assert updated.login_count == 6
    end

    test "Option A (negative) — expr on a guardedstruct field via require_atomic? true action: Ash refuses" do
      {:ok, user} =
        AtomicWithCounter
        |> Ash.Changeset.for_create(:create, %{email: "a2@x.io", login_count: 0})
        |> Ash.create()

      # Default :update action has require_atomic? true. atomic/3 says
      # :not_atomic for our owned field → Ash raises MustBeAtomic.
      assert {:error, %Ash.Error.Framework{errors: [%Ash.Error.Framework.MustBeAtomic{}]}} =
               user
               |> Ash.Changeset.for_update(:update)
               |> Ash.Changeset.atomic_update(:login_count, Ash.Expr.expr(login_count + 1))
               |> Ash.update()
    end

    test "Option B — plain literal on a guardedstruct field stays atomic, sanitize runs" do
      {:ok, user} =
        AtomicWithCounter
        |> Ash.Changeset.for_create(:create, %{email: "b@x.io", login_count: 0})
        |> Ash.create()

      # Plain literals → atomic/3 runs pipeline, returns {:atomic, %{...}}
      # → single-statement UPDATE with sanitized email + validated count.
      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update, %{
          email: "  Bob@X.IO  ",
          login_count: 42
        })
        |> Ash.update()

      assert updated.email == "bob@x.io"
      assert updated.login_count == 42
    end

    test "Option C — atomic_update + expr on a NON-guardedstruct field stays atomic, no bail" do
      {:ok, user} =
        AtomicWithCounter
        |> Ash.Changeset.for_create(:create, %{email: "c@x.io"})
        |> Ash.create()

      # :last_seen_at is a plain Ash attribute (not in guardedstruct).
      # atomic/3 must ignore expr atomics for fields it doesn't own.
      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update)
        |> Ash.Changeset.atomic_update(:last_seen_at, Ash.Expr.expr(now()))
        |> Ash.update()

      assert %DateTime{} = updated.last_seen_at
    end

    test "mixed: owned plain literal + non-owned expr in same changeset — stays atomic" do
      {:ok, user} =
        AtomicWithCounter
        |> Ash.Changeset.for_create(:create, %{email: "d@x.io"})
        |> Ash.create()

      {:ok, updated} =
        user
        |> Ash.Changeset.for_update(:update, %{email: "  Dean@X.IO  "})
        |> Ash.Changeset.atomic_update(:last_seen_at, Ash.Expr.expr(now()))
        |> Ash.update()

      assert updated.email == "dean@x.io"
      assert %DateTime{} = updated.last_seen_at
    end
  end

  describe "domain: rules through Ash.create/1" do
    test "a value inside the domain is created" do
      for auth_type <- [:admin, :moderator] do
        assert {:ok, record} =
                 WithDomainRule
                 |> Ash.Changeset.for_create(:create, %{status: "x", auth_type: auth_type})
                 |> Ash.create()

        assert record.status == "x"
      end
    end

    test "a value outside the domain is refused" do
      assert {:error, %Ash.Error.Invalid{} = err} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{status: "x", auth_type: :guest})
               |> Ash.create()

      assert inspect(err) =~ "status"
    end

    test "a missing field that the domain requires is refused" do
      assert {:error, %Ash.Error.Invalid{} = err} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{status: "x"})
               |> Ash.create()

      assert inspect(err) =~ "status"
    end

    test "an optional (?) rule lets a missing field through" do
      assert {:ok, _} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{auth_type: :admin, note: "n"})
               |> Ash.create()

      assert {:ok, _} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{auth_type: :guest})
               |> Ash.create()
    end

    test "a rule on a field of a sub_field reads the root's value" do
      assert {:ok, _} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{
                 auth_type: :admin,
                 settings: %{mode: "full"}
               })
               |> Ash.create()

      assert {:error, err} =
               WithDomainRule
               |> Ash.Changeset.for_create(:create, %{
                 auth_type: :guest,
                 settings: %{mode: "full"}
               })
               |> Ash.create()

      assert inspect(err) =~ "domain_parameters"
    end
  end

  describe "section options through Ash.create/1" do
    test "main_validator {Mod, :fun} rejects the create" do
      assert {:error, %Ash.Error.Invalid{} = err} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{name: "blocked", slug: "ok"})
               |> Ash.create()

      assert inspect(err) =~ "name is blocked"
    end

    test "main_validator {Mod, :fun} lets a valid create through" do
      assert {:ok, record} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{name: "mishka", slug: "ok"})
               |> Ash.create()

      assert record.name == "MISHKA"
    end

    test "validate_derive serves the validate op" do
      assert {:error, %Ash.Error.Invalid{} = err} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{name: "mishka", slug: "blocked"})
               |> Ash.create()

      assert inspect(err) =~ "slug"
    end

    test "default_when_nil fills a field that was not sent" do
      assert {:ok, %{score: 0}} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{name: "mishka"})
               |> Ash.create()

      assert {:ok, %{score: 100}} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{name: "mishka", score: 500})
               |> Ash.create()
    end

    test "a sub_field's main_validator rejects the create" do
      assert {:error, err} =
               WithSectionRules
               |> Ash.Changeset.for_create(:create, %{
                 name: "mishka",
                 profile: %{nickname: "blocked"}
               })
               |> Ash.create()

      assert inspect(err) =~ "nickname is blocked"
    end
  end

  describe "sub_field errors through Ash.create/1" do
    test "a bad value is an invalid attribute at its field, under the sub_field's path" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{options: %{pages: "maybe"}})

      assert %{field: :pages, path: [:options], vars: [validation: :enum]} = error
      assert error.message =~ "pages"
    end

    test "a bad value two sub_fields deep keeps the whole path" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{options: %{schedule: %{every: "month"}}})

      assert %{field: :every, path: [:options, :schedule]} = error
    end

    test "a bad item of a list sub_field is placed under the list" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{steps: [%{kind: "post"}, %{kind: "video"}]})

      assert %{field: :kind, path: [:steps]} = error
    end

    test "a sub_field's own derive error is at the sub_field" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{steps: []})

      assert %{field: :steps, path: [], vars: [validation: :not_empty]} = error
    end

    test "a key the sub_field does not know is an invalid attribute under it" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{options: %{mode: "x"}})

      assert %{field: :mode, path: [:options], vars: [validation: :authorized_fields]} = error
    end

    test "every bad value is reported, next to a bad value at the top" do
      assert {:error, %Ash.Error.Invalid{errors: errors}} =
               create_nested(%{
                 source: String.duplicate("s", 30),
                 options: %{authors: "invite", pages: "maybe", schedule: %{hour: 30}}
               })

      assert Enum.all?(errors, &match?(%InvalidAttribute{}, &1))

      assert errors |> Enum.map(&{&1.path, &1.field}) |> Enum.sort() == [
               {[], :source},
               {[:options], :authors},
               {[:options], :pages},
               {[:options, :schedule], :hour}
             ]
    end

    test "a conditional_field that matches no child is an invalid attribute at its field" do
      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               create_nested(%{contact: 12})

      assert %{field: :contact, path: [], vars: [validation: :email_r]} = error
    end

    test "an update maps them the same way" do
      assert {:ok, record} = create_nested(%{})

      assert {:error, %Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}} =
               record
               |> Ash.Changeset.for_update(:update, %{options: %{schedule: %{every: "month"}}})
               |> Ash.update()

      assert %{field: :every, path: [:options, :schedule]} = error
    end
  end

  describe "sub_field defaults through Ash.create/1" do
    test "a partial sub_field is stored with the defaults of the fields left out" do
      assert {:ok, record} = create_nested(%{options: %{pages: " publish "}})

      assert record.options == %{
               authors: "connect",
               pages: "publish",
               comments: false,
               schedule: nil
             }

      assert {:ok, built} = WithNestedDefaults.Options.builder(%{pages: " publish "})
      assert record.options == Map.from_struct(built)
    end

    test "an empty sub_field is stored with every default" do
      assert {:ok, %{options: options}} = create_nested(%{options: %{}})
      assert options == %{authors: "connect", pages: "draft", comments: false, schedule: nil}
    end

    test "a sub_field inside a sub_field gets its defaults too" do
      assert {:ok, %{options: options}} = create_nested(%{options: %{schedule: %{hour: 5}}})
      # A plain map: a struct would not be equal to it.
      assert options.schedule == %{every: "day", hour: 5}
    end

    test "every item of a list sub_field gets its defaults" do
      assert {:ok, %{steps: steps}} =
               create_nested(%{steps: [%{kind: "post"}, %{kind: "page", limit: 2}]})

      assert steps == [%{kind: "post", limit: 10}, %{kind: "page", limit: 2}]
    end

    test "a key the sub_field does not declare is kept, as before" do
      assert {:ok, %{steps: [step]}} = create_nested(%{steps: [%{kind: "post", note: "x"}]})
      assert step == %{kind: "post", limit: 10, note: "x"}
    end

    test "an update stores the defaults too" do
      assert {:ok, record} = create_nested(%{options: %{pages: "publish"}})

      assert {:ok, updated} =
               record
               |> Ash.Changeset.for_update(:update, %{options: %{authors: "create"}})
               |> Ash.update()

      assert updated.options == %{
               authors: "create",
               pages: "draft",
               comments: false,
               schedule: nil
             }
    end

    test "a conditional_field's sub_field gets its defaults too" do
      assert {:ok, %{contact: contact}} = create_nested(%{contact: %{number: "0912"}})
      assert contact == %{number: "0912", country: "+98"}

      assert {:ok, %{contact: "a@mishka.group"}} = create_nested(%{contact: "a@mishka.group"})
    end

    test "__guarded_change__/1 fills them and still returns plain maps" do
      assert {:ok, %{options: options, steps: [step]}} =
               WithNestedDefaults.__guarded_change__(%{
                 options: %{schedule: %{}},
                 steps: [%{kind: "page"}]
               })

      assert options == %{
               authors: "connect",
               pages: "draft",
               comments: false,
               schedule: %{every: "day", hour: 3}
             }

      assert step == %{kind: "page", limit: 10}
    end
  end

  describe "sub_field errors and defaults through bulk actions" do
    test "bulk_create stores each row's defaults and places a bad nested value under its row" do
      result =
        Ash.bulk_create(
          [
            %{source: "a", options: %{pages: "publish"}},
            %{source: "b", options: %{pages: "maybe"}}
          ],
          WithNestedDefaults,
          :create,
          return_records?: true,
          return_errors?: true,
          stop_on_error?: false
        )

      assert [%{source: "a", options: options}] = result.records
      assert options == %{authors: "connect", pages: "publish", comments: false, schedule: nil}

      assert [%Ash.Error.Invalid{errors: [%InvalidAttribute{} = error]}] = result.errors
      assert %{field: :pages, path: [1, :options]} = error
    end

    test "bulk_update stores the defaults and places a bad nested value, atomic or streamed" do
      # Ash puts the row's index first on a streamed update.
      for {strategy, path} <- [atomic: [:options, :schedule], stream: [0, :options, :schedule]] do
        assert {:ok, record} = create_nested(%{})
        query = Ash.Query.filter(WithNestedDefaults, id == ^record.id)

        assert %{status: :success, records: [updated]} =
                 Ash.bulk_update(query, :update, %{options: %{pages: "publish"}},
                   strategy: strategy,
                   return_records?: true,
                   return_errors?: true
                 )

        assert updated.options == %{
                 authors: "connect",
                 pages: "publish",
                 comments: false,
                 schedule: nil
               }

        assert %{status: :error, errors: [%Ash.Error.Invalid{errors: [error]}]} =
                 Ash.bulk_update(query, :update, %{options: %{schedule: %{every: "month"}}},
                   strategy: strategy,
                   return_errors?: true
                 )

        assert %InvalidAttribute{field: :every, path: ^path} = error
      end
    end
  end

  defp create_nested(attrs) do
    WithNestedDefaults
    |> Ash.Changeset.for_create(:create, Map.merge(%{source: "wordpress"}, attrs))
    |> Ash.create()
  end

  defp valid_atomic_input(overrides \\ %{}) do
    Map.merge(
      %{
        email: "default@x.com",
        username: "defaultuser",
        age: 25,
        role: "user",
        tenant_id: "11111111-2222-3333-4444-555555555555",
        country_code: "US",
        status: "active"
      },
      Map.new(overrides)
    )
  end
end
