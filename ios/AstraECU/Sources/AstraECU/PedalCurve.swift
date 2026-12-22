import Foundation

/// Curva de resposta do pedal extraída dos bins ME7.9.6 (Astra 2.0 Flex 2007).
///
/// Fonte: dumps 512 KB (Bosch ME7.9.6, HW 0261201620), região 0x14876–0x149AD:
/// tabela 13 linhas (RPM) × 12 colunas (posição do pedal), valores u16.
/// As linhas são armazenadas com o pedal crescente (0% → 100%).
///
/// Eixos assumidos (não gravados no bin — documentar antes de usar em produção):
///   - RPM:   0, 500, 1000, ..., 6000 (13 pontos)
///   - Pedal: 0, 9.09, 18.18, ..., 100 (12 pontos uniformes)
///
/// A variante STREET (resposta mais rápida) tem valores >= ORIGINAL em todos
/// os pontos — é a base da redução do atraso do pedal.
enum PedalCurve {
    static let rpmBreakpoints: [Double] = [0, 500, 1000, 1500, 2000, 2500, 3000, 3500, 4000, 4500, 5000, 5500, 6000]
    static let pedalBreakpoints: [Double] = [0.0, 9.0909, 18.1818, 27.2727, 36.3636, 45.4545, 54.5455, 63.6364, 72.7273, 81.8182, 90.9091, 100.0]

    static let originalTable: [[Double]] = [
        [2486.0, 3034.0, 3202.0, 3587.0, 3964.0, 4382.0, 4946.0, 5692.0, 6396.0, 7161.0, 8150.0, 9254.0],
        [5093.0, 5813.0, 6134.0, 6358.0, 6882.0, 7374.0, 8492.0, 9778.0, 10722.0, 11980.0, 12819.0, 13736.0],
        [8359.0, 9012.0, 9609.0, 9955.0, 10622.0, 11346.0, 12140.0, 13317.0, 14470.0, 15388.0, 16384.0, 17328.0],
        [11980.0, 12708.0, 13354.0, 13758.0, 14502.0, 15359.0, 16229.0, 16856.0, 17957.0, 18979.0, 19975.0, 20941.0],
        [15222.0, 15947.0, 16407.0, 16895.0, 17672.0, 18396.0, 19362.0, 20185.0, 20946.0, 21758.0, 22435.0, 23122.0],
        [18193.0, 18638.0, 19278.0, 19885.0, 20611.0, 21299.0, 22252.0, 22970.0, 23566.0, 24065.0, 24744.0, 25218.0],
        [20385.0, 21053.0, 21758.0, 22331.0, 23003.0, 23560.0, 24331.0, 24912.0, 25428.0, 25952.0, 26467.0, 27099.0],
        [22548.0, 22954.0, 23593.0, 24019.0, 24707.0, 25234.0, 25983.0, 26564.0, 26974.0, 27525.0, 28027.0, 28770.0],
        [24105.0, 24576.0, 25199.0, 25625.0, 26149.0, 26706.0, 27427.0, 27945.0, 28460.0, 29098.0, 29688.0, 30376.0],
        [25952.0, 26365.0, 26955.0, 27407.0, 27997.0, 28528.0, 29118.0, 29570.0, 30048.0, 30638.0, 31246.0, 32113.0],
        [28665.0, 29157.0, 29570.0, 29963.0, 30376.0, 30789.0, 31241.0, 31674.0, 32165.0, 32853.0, 33325.0, 34079.0],
        [31792.0, 32027.0, 32480.0, 32775.0, 33089.0, 33482.0, 33915.0, 34275.0, 34800.0, 35193.0, 35940.0, 36504.0],
        [34878.0, 35212.0, 35409.0, 35684.0, 36058.0, 36353.0, 36726.0, 37021.0, 37552.0, 38024.0, 38319.0, 38850.0],
    ]

    static let streetTable: [[Double]] = [
        [3007.0, 3590.0, 3788.0, 4141.0, 4548.0, 4980.0, 5655.0, 6509.0, 7261.0, 8125.0, 9084.0, 10150.0],
        [6318.0, 7013.0, 7437.0, 7707.0, 8284.0, 8864.0, 9860.0, 11105.0, 12128.0, 13258.0, 14156.0, 15083.0],
        [11075.0, 11784.0, 12418.0, 12807.0, 13532.0, 14356.0, 15207.0, 15971.0, 17085.0, 18081.0, 19077.0, 20038.0],
        [16071.0, 16716.0, 17227.0, 17749.0, 18512.0, 19225.0, 20188.0, 20981.0, 21695.0, 22417.0, 23095.0, 23721.0],
        [18819.0, 19328.0, 19987.0, 20584.0, 21294.0, 21945.0, 22846.0, 23525.0, 24098.0, 24604.0, 25236.0, 25755.0],
        [21312.0, 21868.0, 22544.0, 23054.0, 23733.0, 24277.0, 25039.0, 25620.0, 26091.0, 26626.0, 27136.0, 27815.0],
        [23438.0, 23881.0, 24511.0, 24937.0, 25531.0, 26075.0, 26808.0, 27353.0, 27823.0, 28424.0, 28976.0, 29688.0],
        [25160.0, 25598.0, 26202.0, 26643.0, 27205.0, 27747.0, 28393.0, 28874.0, 29367.0, 29978.0, 30578.0, 31369.0],
        [27308.0, 27761.0, 28262.0, 28685.0, 29186.0, 29658.0, 30180.0, 30622.0, 31106.0, 31746.0, 32286.0, 33096.0],
        [29838.0, 30233.0, 30661.0, 31018.0, 31393.0, 31799.0, 32244.0, 32649.0, 33153.0, 33730.0, 34306.0, 34988.0],
        [32478.0, 32735.0, 33131.0, 33421.0, 33749.0, 34120.0, 34540.0, 34885.0, 35412.0, 35822.0, 36469.0, 37025.0],
        [34535.0, 34858.0, 35084.0, 35361.0, 35728.0, 36034.0, 36414.0, 36716.0, 37246.0, 37709.0, 38055.0, 38589.0],
        [37100.0, 37267.0, 37366.0, 37503.0, 37690.0, 37838.0, 38024.0, 38172.0, 38437.0, 38673.0, 38820.0, 39086.0],
    ]

    /// Retorna o valor bruto interpolado (bilinear) para RPM e pedal dados.
    /// Valores fora da faixa são limitados (clamp) aos extremos da tabela.
    static func lookup(rpm: Double, pedalPct: Double, table: [[Double]]) -> Double {
        let rpmClamped = min(max(rpm, rpmBreakpoints.first ?? 0), rpmBreakpoints.last ?? 0)
        let pedalClamped = min(max(pedalPct, pedalBreakpoints.first ?? 0), pedalBreakpoints.last ?? 100)
        let (ri, rf) = bracket(rpmClamped, in: rpmBreakpoints)
        let (pi, pf) = bracket(pedalClamped, in: pedalBreakpoints)
        let v00 = table[ri][pi]
        let v01 = table[ri][pi + 1]
        let v10 = table[ri + 1][pi]
        let v11 = table[ri + 1][pi + 1]
        let top = v00 + (v01 - v00) * pf
        let bottom = v10 + (v11 - v10) * pf
        return top + (bottom - top) * rf
    }

    /// Resposta normalizada 0..1 (lookup / maior valor da tabela).
    static func response(rpm: Double, pedalPct: Double, table: [[Double]]) -> Double {
        let maxValue = table.flatMap { $0 }.max() ?? 1
        return lookup(rpm: rpm, pedalPct: pedalPct, table: table) / maxValue
    }

    private static func bracket(_ x: Double, in breakpoints: [Double]) -> (Int, Double) {
        if x <= breakpoints[0] { return (0, 0.0) }
        if x >= breakpoints[breakpoints.count - 1] { return (breakpoints.count - 2, 1.0) }
        for i in 0..<(breakpoints.count - 1) {
            if x >= breakpoints[i] && x <= breakpoints[i + 1] {
                let span = breakpoints[i + 1] - breakpoints[i]
                return (i, span > 0 ? (x - breakpoints[i]) / span : 0.0)
            }
        }
        return (breakpoints.count - 2, 1.0)
    }
}
