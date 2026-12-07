import random
def make(seed, frames=100000):
    """Input script: frame -> (SWCHA, SWCHB, INPT4). Reset pressed at 60-64,
    then a random joystick direction / fire every 12 frames."""
    rng = random.Random(seed)
    dirs = [0xFF, 0xEF, 0xDF, 0xBF, 0x7F, 0xFF]   # none, up, down, left, right
    plan = {}
    for blk in range(frames // 12 + 1):
        plan[blk] = (rng.choice(dirs), 0x00 if rng.random() < 0.3 else 0x80)
    def f(frame):
        swchb = 0x0A if 60 <= frame < 65 else 0x0B
        if frame < 70:
            return 0xFF, swchb, 0x80
        a, b = plan[frame // 12]
        return a, swchb, b
    return f
