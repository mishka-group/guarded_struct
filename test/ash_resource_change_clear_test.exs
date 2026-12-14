defmodule GuardedStructTest.AshResourceChangeClearTest do
  use ExUnit.Case, async: false

  @moduletag capture_log: true

  alias GuardedStructTest.AshResources.ClearableAccount

  setup do
    stale =
      ClearableAccount
      |> Ash.Changeset.for_create(:create, %{email: "a@x.io"})
      |> Ash.create!()

    stale
    |> Ash.Changeset.for_update(:update, %{token: "secret"})
    |> Ash.update!()

    %{stale: stale}
  end

  describe "an action that clears an unguarded attribute, run on a stale record" do
    for action <- [
          :clear_with_atomic_update,
          :clear_with_set_attribute,
          :clear_with_atomic_update_imperative
        ] do
      test "#{action} clears the value in the data layer", %{stale: stale} do
        assert stale.token == nil
        assert Ash.get!(ClearableAccount, stale.id).token == "secret"

        assert {:ok, _} =
                 stale
                 |> Ash.Changeset.for_update(unquote(action), %{})
                 |> Ash.update()

        assert Ash.get!(ClearableAccount, stale.id).token == nil
      end
    end
  end

  describe "the guarded field next to unguarded ones" do
    for action <- [:update, :update_imperative] do
      test "#{action} cleans the guarded field and leaves the unguarded value as given",
           %{stale: stale} do
        {:ok, updated} =
          stale
          |> Ash.Changeset.for_update(unquote(action), %{email: "  NEW@X.IO ", note: "  Keep Me "})
          |> Ash.update()

        assert updated.email == "new@x.io"
        assert updated.note == "  Keep Me "

        assert %{email: "new@x.io", note: "  Keep Me ", token: "secret"} =
                 Ash.get!(ClearableAccount, stale.id)
      end

      test "#{action} still refuses a guarded value that fails validation", %{stale: stale} do
        assert {:error, %Ash.Error.Invalid{errors: errors}} =
                 stale
                 |> Ash.Changeset.for_update(unquote(action), %{email: "not-an-email", note: "x"})
                 |> Ash.update()

        assert Enum.any?(errors, &match?(%Ash.Error.Changes.InvalidAttribute{field: :email}, &1))
        assert Ash.get!(ClearableAccount, stale.id).email == "a@x.io"
      end
    end
  end
end
