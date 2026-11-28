# lmmlab

Guided, deterministic workflow for longitudinal mixed models (LMM and GLMM):
data -> variable roles -> model -> covariance structures (G/R) -> selection -> diagnostics.

Status: stages 0-4 done (capability probe, data/roles/validators, covariance-structure registry, model spec + code generation, unified fit record with mmrm and nlme adapters). Design and roadmap: [docs/PLAN.md](docs/PLAN.md).

Tests: `testthat::test_local('.')`. Engine-grounded registry tests run on demand: `LMMLAB_ENGINE_TESTS=1`.
