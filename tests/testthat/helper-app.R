.complete_test_goal <- function(session, hypothesis = "Compare treatment groups at week 8") {
  session$setInputs(goal_effect = "visit", goal_hypothesis = hypothesis,
                    goal_target = "population", goal_time = "planned", apply_goal = 1L)
}
