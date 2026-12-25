"""What Station Nine has for two players only, and what stands in its place for one (deep/docs/COOP_STORY.md)."""


def add(L):
    # The Line is handed out on the jetty; the middle of it is let down from underneath (pair_jetty.gd)
    L.node("PairJetty", (0, 0, 0), name="PairJetty", groups=["coop_only"])
