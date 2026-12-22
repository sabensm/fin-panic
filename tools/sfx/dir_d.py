"""D. RUBBER SHARKS. The beach is real (B: wood, shell, bottles, water) and only the sharks are inflatable (A), so nothing
else in the game can be mistaken for one."""
from dir_b import *
import dir_a as A
NAME, TITLE = "d", "Rubber Sharks"
arrive, windup, circle, strike, tubepop = A.arrive, A.windup, A.circle, A.strike, A.tubepop
def caught(i=0): return A.caught(i)
