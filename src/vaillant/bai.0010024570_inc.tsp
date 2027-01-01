import "@ebusd/ebus-typespec";
import "./_templates.tsp";
import "./bai.308523_inc.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Str;
namespace Vaillant;

namespace Bai._0010024570_inc {
  // ,BAI00,ecoTEC plus 0010024570 VCW 32CS/1-5 (SW 1301, HW 8404)

  /** included parts */
  union _includes {
    Bai._308523_inc,
  }

  // d.xx values are read with b51a 05 00 0c <d-number>.
  // Reply: 2 bytes flags, 1 byte type, then value, min, max (2 bytes each) and step.
  // The gateway (master f1) polls some of them, these are passive only.
  // The others are read on request. There are no write messages for b51a here.

  /** default *u */
  @passive
  @base(MF, 0x1a, 0x5, 0, 0xc)
  model u {
    @maxLength(3)
    ign: IGN;
  }

  /** default *r */
  @base(MF, 0x1a, 0x5, 0, 0xc)
  model r_1 {
    @maxLength(3)
    ign: IGN;
  }

  /** d.00 heating power limit, empty if set to auto */
  @inherit(u)
  @ext(0)
  model DiaPartloadHcKW {
    @unit("kW")
    @divisor(10)
    value: UIN;
  }

  /** d.20 max DHW temperature */
  @inherit(r_1)
  @ext(0x14)
  model DiaHwcTempMax {
    value: temp;
  }

  /** d.71 max heating flow temperature */
  @inherit(r_1)
  @ext(0x47)
  model DiaFlowsetHcMax {
    value: temp;
  }

  /** d.77 storage charging power limit */
  @inherit(u)
  @ext(0x4d)
  model DiaPartloadHwcKW {
    @unit("kW")
    @divisor(10)
    value: UIN;
  }

  /** d.80 central heating operation hours */
  @inherit(u)
  @ext(0x50)
  model DiaHcHours {
    value: hoursum2;
  }

  /** d.81 water heating operation hours */
  @inherit(u)
  @ext(0x51)
  model DiaHwcHours {
    value: hoursum2;
  }

  /** d.82 burner starts heating */
  @inherit(u)
  @ext(0x52)
  model DiaHcStarts {
    @factor(100)
    value: UIN;
  }

  /** d.83 burner starts DHW */
  @inherit(u)
  @ext(0x53)
  model DiaHwcStarts {
    @factor(100)
    value: UIN;
  }

  /** d.84 hours till next service */
  @inherit(u)
  @ext(0x54)
  model DiaHoursTillService {
    value: hoursum2;
  }

  /** d.85 min heating power */
  @inherit(r_1)
  @ext(0x55)
  model DiaPowerMinKW {
    @unit("kW")
    @divisor(10)
    value: UIN;
  }
}
