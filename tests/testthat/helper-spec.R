fev_study <- function() lmm_roles(lmm_propose_roles(mmrm::fev_data), response = "FEV1")
sleep_study <- function(...) {
  lmm_roles(lme4::sleepstudy, response = "Reaction", subject = "Subject", time_cont = "Days", ...)
}
count_study <- function() {
  g <- lme4::grouseticks; g$INDEX <- as.numeric(as.character(g$INDEX))   # INDEX is a factor in the source data
  lmm_roles(g, response = "TICKS", subject = "BROOD", time_cont = "INDEX")
}
binary_study <- function() {
  s <- lme4::sleepstudy; s$slow <- as.integer(s$Reaction > 290)
  lmm_roles(s, response = "slow", subject = "Subject", time_cont = "Days")
}
