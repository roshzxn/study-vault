import re

with open('lib/features/vault/presentation/providers/vault_provider.dart', 'r') as f:
    content = f.read()

# Fix _fetchMaterials result handling
# Find the section from 'final materialsRes = await _repository.getMaterials(' to the end of the update block
pattern = r'final materialsRes = await _repository\.getMaterials\(.*?\);'
# This is a bit risky with regex. I'll use a more precise replacement.

# I'll just replace the specific block of code.
start_marker = 'if (materialsRes is FailureResult) {'
end_marker = 'state = state.copyWith(\n        materials: page == 0 ? newMaterials : [...state.materials, ...newMaterials],\n        currentPage: page,\n        hasMore: hasMore,\n        isLoading: page == 0 ? false : state.isLoading,\n        isPaginationLoading: false,\n      );\n    }'

# Search for the block and replace it
# Actually, I'll just rewrite the whole _fetchMaterials method if I can, but it's long.
# Let's use a simpler regex to replace the Result handling.

# Fix all 'is FailureResult' and 'as Success' in the file.
content = content.replace('if (initRes is FailureResult) {', 'initRes.fold((val) {}, (failure) {')
# This is getting complex. I will just rewrite the problematic parts carefully.

# I will use a python script to replace the logic in _fetchMaterials, _fetchFoldersAndBreadcrumbs, etc.
