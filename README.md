# lmmlab

Guided, deterministic workflow for longitudinal mixed models (LMM and GLMM):
data -> variable roles -> model -> covariance structures (G/R) -> selection -> diagnostics.

Status: stages 0-2 done (capability probe, data/roles/validators, covariance-structure registry). Design and roadmap: [docs/PLAN.md](docs/PLAN.md).

Tests: `testthat::test_local('.')`. Engine-grounded registry tests run on demand: `LMMLAB_ENGINE_TESTS=1`.
