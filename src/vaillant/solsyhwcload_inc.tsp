import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Vaillant;

namespace Solsyhwcload_inc {
  // storage loading state the auroMATIC 620 remote unit (0x10) repeatedly sends to its own circuits

  /** default *uw */
  @write
  @passive
  @base(MF, 0x5)
  model uw {}

  /** storage loading state */
  @inherit(uw)
  @ext(0x27)
  model SetHwcLoad {
    /** storage loading circuit */
    circuit: onoff;

    /** flow temperature VF1 */
    flowtemp: temp0;

    /** storage loading active */
    active: onoff;
  }
}
