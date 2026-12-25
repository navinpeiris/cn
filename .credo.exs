%{
  configs: [
    %{
      name: "default",
      files: %{included: ["mix.exs", "lib/", "test/"]},
      strict: true,
      checks: %{
        extra:
          [
            {Credo.Check.Design.SkipTestWithoutComment, []},
            {Credo.Check.Readability.ImplTrue, []},
            {Credo.Check.Readability.NestedFunctionCalls, []},
            {Credo.Check.Readability.OneArityFunctionInPipe, []},
            {Credo.Check.Readability.SeparateAliasRequire, []},
            {Credo.Check.Readability.SingleFunctionToBlockPipe, []},
            {Credo.Check.Readability.StrictModuleLayout, []},
            {Credo.Check.Readability.WithCustomTaggedTuple, []},
            {Credo.Check.Refactor.DoubleBooleanNegation, []},
            {Credo.Check.Refactor.FilterReject, []},
            {Credo.Check.Refactor.IoPuts, []},
            {Credo.Check.Refactor.MapMap, []},
            {Credo.Check.Refactor.PassAsyncInTestCases, []},
            {Credo.Check.Refactor.RejectFilter, []},
            {Credo.Check.Refactor.UtcNowTruncate, []},
            {Credo.Check.Warning.MapGetUnsafePass, []},
            {Credo.Check.Warning.MixEnv, []}
          ] ++
            Rbtz.CredoChecks.all_replacing([
              {Rbtz.CredoChecks.Design.NoSpecs, false},
              # rbtz_credo_checks 0.11.0 crashes on `__MODULE__.Name.function()` calls.
              {Rbtz.CredoChecks.Readability.PreferSelectorModuleAttributes, false}
            ])
      }
    }
  ]
}
