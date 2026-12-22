"""
pedal_curve.py — Curva de resposta do pedal (tabela extraída dos bins ME7.9.6)

Fonte: dumps 512 KB do Astra 2.0 Flex 2007 (Bosch ME7.9.6, HW 0261201620).
Região 0x14876–0x149AD: tabela 13 linhas (RPM) × 12 colunas (posição do
pedal), valores u16 (counts do atuador / filtro de resposta).

Estrutura confirmada por monotonicidade: cada linha decresce da esquerda
para a direita no dump (coluna 0 = pedal 100%, coluna 11 = pedal 0%).
Aqui as linhas são armazenadas invertidas: índice 0 = pedal 0%,
índice 11 = pedal 100%.

Eixos assumidos (não gravados no bin — documentar antes de usar em produção):
  - RPM:   0, 500, 1000, ..., 6000 (13 pontos)
  - Pedal: 0, 9.09, 18.18, ..., 100 (12 pontos uniformes)

A variante STREET (resposta mais rápida) tem valores >= ORIGINAL em todos
os pontos — é a base da redução do atraso do pedal.
"""

# Breakpoints assumidos (ver docstring)
RPM_BREAKPOINTS = [i * 500 for i in range(13)]          # 0..6000
PEDAL_BREAKPOINTS = [round(i * 100 / 11, 4) for i in range(12)]  # 0..100

ORIGINAL_TABLE = [
    [2486, 3034, 3202, 3587, 3964, 4382, 4946, 5692, 6396, 7161, 8150, 9254],
    [5093, 5813, 6134, 6358, 6882, 7374, 8492, 9778, 10722, 11980, 12819, 13736],
    [8359, 9012, 9609, 9955, 10622, 11346, 12140, 13317, 14470, 15388, 16384, 17328],
    [11980, 12708, 13354, 13758, 14502, 15359, 16229, 16856, 17957, 18979, 19975, 20941],
    [15222, 15947, 16407, 16895, 17672, 18396, 19362, 20185, 20946, 21758, 22435, 23122],
    [18193, 18638, 19278, 19885, 20611, 21299, 22252, 22970, 23566, 24065, 24744, 25218],
    [20385, 21053, 21758, 22331, 23003, 23560, 24331, 24912, 25428, 25952, 26467, 27099],
    [22548, 22954, 23593, 24019, 24707, 25234, 25983, 26564, 26974, 27525, 28027, 28770],
    [24105, 24576, 25199, 25625, 26149, 26706, 27427, 27945, 28460, 29098, 29688, 30376],
    [25952, 26365, 26955, 27407, 27997, 28528, 29118, 29570, 30048, 30638, 31246, 32113],
    [28665, 29157, 29570, 29963, 30376, 30789, 31241, 31674, 32165, 32853, 33325, 34079],
    [31792, 32027, 32480, 32775, 33089, 33482, 33915, 34275, 34800, 35193, 35940, 36504],
    [34878, 35212, 35409, 35684, 36058, 36353, 36726, 37021, 37552, 38024, 38319, 38850],
]

STREET_TABLE = [
    [3007, 3590, 3788, 4141, 4548, 4980, 5655, 6509, 7261, 8125, 9084, 10150],
    [6318, 7013, 7437, 7707, 8284, 8864, 9860, 11105, 12128, 13258, 14156, 15083],
    [11075, 11784, 12418, 12807, 13532, 14356, 15207, 15971, 17085, 18081, 19077, 20038],
    [16071, 16716, 17227, 17749, 18512, 19225, 20188, 20981, 21695, 22417, 23095, 23721],
    [18819, 19328, 19987, 20584, 21294, 21945, 22846, 23525, 24098, 24604, 25236, 25755],
    [21312, 21868, 22544, 23054, 23733, 24277, 25039, 25620, 26091, 26626, 27136, 27815],
    [23438, 23881, 24511, 24937, 25531, 26075, 26808, 27353, 27823, 28424, 28976, 29688],
    [25160, 25598, 26202, 26643, 27205, 27747, 28393, 28874, 29367, 29978, 30578, 31369],
    [27308, 27761, 28262, 28685, 29186, 29658, 30180, 30622, 31106, 31746, 32286, 33096],
    [29838, 30233, 30661, 31018, 31393, 31799, 32244, 32649, 33153, 33730, 34306, 34988],
    [32478, 32735, 33131, 33421, 33749, 34120, 34540, 34885, 35412, 35822, 36469, 37025],
    [34535, 34858, 35084, 35361, 35728, 36034, 36414, 36716, 37246, 37709, 38055, 38589],
    [37100, 37267, 37366, 37503, 37690, 37838, 38024, 38172, 38437, 38673, 38820, 39086],
]

def _clamp(value, lo, hi):
    return max(lo, min(hi, value))


def _find_bracket(x, breakpoints):
    """Retorna (índice inferior, fração 0..1) para interpolação linear."""
    if x <= breakpoints[0]:
        return 0, 0.0
    if x >= breakpoints[-1]:
        return len(breakpoints) - 2, 1.0
    for i in range(len(breakpoints) - 1):
        if breakpoints[i] <= x <= breakpoints[i + 1]:
            span = breakpoints[i + 1] - breakpoints[i]
            return i, (x - breakpoints[i]) / span if span else 0.0
    return len(breakpoints) - 2, 1.0


class PedalCurve:
    """Curva de resposta do pedal: RPM × posição do pedal -> valor bruto.

    A interpolação é bilinear sobre os breakpoints de RPM e de pedal.
    Valores fora da faixa são limitados (clamp) aos extremos da tabela.
    """

    def __init__(self, table, rpm_breakpoints=None, pedal_breakpoints=None, name=""):
        self.table = table
        self.rpm_breakpoints = rpm_breakpoints or RPM_BREAKPOINTS
        self.pedal_breakpoints = pedal_breakpoints or PEDAL_BREAKPOINTS
        self.name = name or "PedalCurve"
        # Normalização: maior valor da tabela (resposta máxima = 1.0)
        self.max_value = max(max(row) for row in table)

    def lookup(self, rpm: float, pedal_pct: float) -> float:
        """Valor bruto interpolado (bilinear) para RPM e pedal dados."""
        rpm = _clamp(rpm, self.rpm_breakpoints[0], self.rpm_breakpoints[-1])
        pedal = _clamp(pedal_pct, self.pedal_breakpoints[0], self.pedal_breakpoints[-1])
        ri, rf = _find_bracket(rpm, self.rpm_breakpoints)
        pi, pf = _find_bracket(pedal, self.pedal_breakpoints)
        r0, r1 = self.table[ri], self.table[ri + 1]
        v00 = r0[pi]
        v01 = r0[pi + 1]
        v10 = r1[pi]
        v11 = r1[pi + 1]
        top = v00 + (v01 - v00) * pf
        bottom = v10 + (v11 - v10) * pf
        return top + (bottom - top) * rf

    def response(self, rpm: float, pedal_pct: float) -> float:
        """Resposta normalizada 0..1 (lookup / maior valor da tabela)."""
        return self.lookup(rpm, pedal_pct) / self.max_value


def original_curve() -> PedalCurve:
    return PedalCurve(ORIGINAL_TABLE, name="Original")


def street_curve() -> PedalCurve:
    return PedalCurve(STREET_TABLE, name="Street")


if __name__ == "__main__":
    orig = original_curve()
    street = street_curve()
    print(f"Original: {len(orig.rpm_breakpoints)} RPM x {len(orig.pedal_breakpoints)} pedal, max={orig.max_value}")
    print(f"Street:   {len(street.rpm_breakpoints)} RPM x {len(street.pedal_breakpoints)} pedal, max={street.max_value}")
    for rpm, pedal in [(0, 0), (0, 100), (3000, 50), (6000, 100)]:
        print(f"  rpm={rpm:5d} pedal={pedal:3d}%  original={orig.lookup(rpm, pedal):8.1f}  street={street.lookup(rpm, pedal):8.1f}")
