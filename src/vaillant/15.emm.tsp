import "@ebusd/ebus-typespec";
import "./_templates.tsp";
import "./bai.emm_inc.tsp";
using Ebus;
namespace Vaillant;

@zz(0x08)
namespace Emm {
  union _includes {
    Bai.Emm_inc,
  }
}
