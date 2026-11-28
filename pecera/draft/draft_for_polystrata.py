# Makes a DFlash2 drafter file PolyStrata's strata-poly accepts for Inkling-2-Mini, from the llama.cpp GGUFs we already have:
# the Q8_0 file's tensors, with the selector codebooks taken at BF16 from the BF16 file (strata-poly reads them as BF16 rows),
# plus the dflash.vocab_size key it checks against the target's vocabulary.
# usage: python draft_for_polystrata.py <q8_0.gguf> <bf16.gguf> <vocab_size> <out.gguf>
import sys
from gguf import GGUFReader, GGUFWriter, GGUFValueType

q8_path, bf_path, vocab, out_path = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
q, b = GGUFReader(q8_path), GGUFReader(bf_path)
swap = {'selector_predecessor.weight', 'selector_successor.weight'}
bft = {t.name: t for t in b.tensors if t.name in swap}
assert set(bft) == swap
import numpy as np
# strata-poly reads the codebooks as [rank, padded vocab] rows and only ever picks candidates below vocab_size_unpadded,
# so the padding rows are zeros.
class Padded:
    def __init__(self, t, rows):
        d = np.asarray(t.data)
        self.name, self.tensor_type = t.name, t.tensor_type
        self.data = np.concatenate([d, np.zeros((rows - d.shape[0],) + d.shape[1:], dtype=d.dtype)])
tensors = [Padded(bft[t.name], vocab) if t.name in swap else t for t in q.tensors]

w = GGUFWriter(out_path, q.fields['general.architecture'].contents())
for name, field in q.fields.items():
    if name.startswith('GGUF.') or name == 'general.architecture':
        continue
    vtype = field.types[0]
    w.add_key_value(name, field.contents(), vtype, sub_type=field.types[-1] if vtype == GGUFValueType.ARRAY else None)
assert 'dflash.vocab_size' not in q.fields
w.add_uint32('dflash.vocab_size', vocab)
for t in tensors:
    w.add_tensor_info(t.name, t.data.shape, t.data.dtype, t.data.nbytes, t.tensor_type)
w.write_header_to_file()
w.write_kv_data_to_file()
w.write_ti_data_to_file()
for t in tensors:
    w.write_tensor_data(t.data)
w.close()
o = GGUFReader(out_path)
print('ok', len(o.tensors), 'tensors', [(t.name, t.tensor_type.name) for t in o.tensors if t.name in swap], o.fields['dflash.vocab_size'].contents())
