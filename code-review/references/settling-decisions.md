# Settling Decisions

Settle a round's open decisions with the other agent, so the run can finish without the user.

1. Put aside every item that would need something destructive, such as deleting data, or anything that needs credentials. Agreement between agents is not permission. Finish everything else, and list the item under **Needs you** with the smallest action the user has to take.
2. Take all the remaining open decisions of the round to one debate: follow the `second-opinion` skill in debate mode. Send each finding in full, the code and spec lines it rests on, and the options you see.
3. Skip that skill's "Always ask" list and its rule that disputes go to the user. Here the two agents settle those choices too. Note which list entry each such choice matches, because the report puts them first.
4. Record each result:
   - **Agreed:** use the agreed option.
   - **Still disputed:** take the smallest option that is easy to undo. If there is none, leave the finding unfixed and list it as open. A posted comment is not easy to undo, so in comment mode leave a disputed finding open and do not post it.
   - **Other agent unavailable, or `second-opinion` not installed:** decide alone, even if the fix itself is blocked too, and label it "one agent's opinion".

A finding settled as needing a change counts as accepted from then on. A decision can also be that no change is needed. Do not reopen a settled decision in a later round.
