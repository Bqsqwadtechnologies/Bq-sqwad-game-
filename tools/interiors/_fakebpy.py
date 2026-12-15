import sys, types
class Any:
    def __getattr__(self, k): return Any()
    def __call__(self, *a, **k): return Any()
    def __getitem__(self, k): return Any()
    def __setitem__(self, k, v): pass
    def __iter__(self): return iter([])
    def __len__(self): return 0
    def __bool__(self): return True
    def __float__(self): return 0.0
    def __int__(self): return 0
m = types.ModuleType("bpy")
m.__getattr__ = lambda k: Any()
sys.modules["bpy"] = m
sys.modules["bmesh"] = m
sys.modules["mathutils"] = m
