trial <- expand.grid(VISIT = factor(1:5), ID = factor(1:100))
visit_index <- as.integer(trial$VISIT)
trial$WEEK <- c(0, 1, 2, 4, 8)[visit_index]
trial$ADY <- 7 * trial$WEEK + stats::runif(nrow(trial), -1.6, 1.6)
sd_visit <- c(.7, 1.1, .9, 1.4, 1.2)
trial$Y <- unlist(lapply(split(trial, trial$ID), function(d) {
  D <- diag(sd_visit[as.integer(d$VISIT)])
  C <- .82^abs(outer(d$ADY, d$ADY, "-"))
  mean <- .4 * d$WEEK + stats::rnorm(1) + stats::rnorm(1, sd = .2) * d$WEEK
  mean + drop(t(chol(D %*% C %*% D)) %*% stats::rnorm(nrow(d)))
}), use.names = FALSE)
trial$ACTARM <- factor(ifelse(as.integer(trial$ID) %% 2L, "Control", "Treatment"))
trial$BASE <- stats::rnorm(nlevels(trial$ID))[as.integer(trial$ID)]
trial$PLANNED_DAY <- 7 * trial$WEEK
trial$Y <- trial$Y + .4 * trial$BASE + .08 * (trial$ADY - trial$PLANNED_DAY)
