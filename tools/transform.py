# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Apply hash-bound numeric spans and TRP-authored additions to generated text.

Recipes store neither deleted instructions nor NVIDIA source context. A changed
base, invalid span or changed result refuses before any program is assembled.
"""
import hashlib


def digest(text):
    return hashlib.sha256(text.encode('ascii')).hexdigest()


def apply_recipe(base, recipe):
    if digest(base) != recipe['base_sha256']:
        raise ValueError('generated transform base differs')
    out = []
    for op in recipe['ops']:
        if 'copy' in op:
            start, count = op['copy']
            if start < 0 or count < 0 or start > len(base) or count > len(base)-start:
                raise ValueError('numeric span outside generated base')
            out.append(base[start:start+count])
        elif set(op) == {'add'}:
            out.append(op['add'])
        else:
            raise ValueError('unknown transform operation')
    text = ''.join(out)
    if digest(text) != recipe['result_sha256']:
        raise ValueError('transform result differs')
    return text
