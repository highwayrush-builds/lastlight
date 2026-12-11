import glob, wave, os

# Two paths through the story: the "give" ending and the "refuse" ending.
common = ["01_open_a", "02_open_b", "05_gather_a", "06_gather_b",
          "07_theft_a", "08_theft_b", "09_theft_c",
          "12_smell_a", "13_smell_b", "14_smell_c",
          "15_door_a", "16_door_b", "17_door_c", "18_door_d"]
give = ["03_open_c1", "10_theft_c1", "19_door_c1", "21_end_give_a", "22_end_give_b"]
refuse = ["04_open_c2", "11_theft_c2", "20_door_c2", "23_end_refuse_a", "24_end_refuse_b"]

d = "/downloads/coop-source/assets/vo/salma"


def dur(name):
    p = os.path.join(d, name + ".wav")
    with wave.open(p, "rb") as w:
        return w.getnframes() / float(w.getframerate())


def path_total(names):
    return sum(dur(n) for n in names)


g = path_total(common + give)
r = path_total(common + refuse)
print("give path spoken seconds: %.1f" % g)
print("refuse path spoken seconds: %.1f" % r)
print("shortest line: %.2f  longest: %.2f" % (min(dur(os.path.basename(f)[:-4]) for f in glob.glob(d + "/*.wav")),
                                              max(dur(os.path.basename(f)[:-4]) for f in glob.glob(d + "/*.wav"))))
