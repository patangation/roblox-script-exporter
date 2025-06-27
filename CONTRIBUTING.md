# Contributing to Roblox Script Exporter

Thank you for your interest in contributing to the Roblox Script Exporter! This document provides guidelines and information for contributors.

## 🤝 How to Contribute

### Reporting Bugs

Before creating bug reports, please check the issue tracker to avoid duplicates. When creating a bug report, include:

- **Clear description** of the issue
- **Steps to reproduce** the problem
- **Expected vs actual behavior**
- **System information** (OS, Lune version)
- **Sample files** if possible (without sensitive content)

### Suggesting Features

Feature requests are welcome! Please:

- **Search existing issues** to avoid duplicates
- **Describe the feature** in detail
- **Explain the use case** and why it would be valuable
- **Consider implementation complexity** and backwards compatibility

### Code Contributions

1. **Fork the repository**
2. **Create a feature branch** from `main`
   ```bash
   git checkout -b feature/your-feature-name
   ```
3. **Make your changes** following the code style guidelines
4. **Test your changes** thoroughly
5. **Commit with clear messages**
   ```bash
   git commit -m "Add feature: brief description"
   ```
6. **Push to your fork**
   ```bash
   git push origin feature/your-feature-name
   ```
7. **Create a Pull Request** with a clear description

### Code Style Guidelines

- **Use descriptive variable names**
- **Add comments for complex logic**
- **Follow existing indentation** (4 spaces)
- **Keep functions focused** and reasonably sized
- **Use consistent error handling**

### Testing

Before submitting:

- **Test with various .rbxl files** of different sizes and complexities
- **Verify output structure** matches expectations
- **Check for proper error handling** with invalid inputs
- **Test on different operating systems** if possible

## 🔧 Development Setup

1. **Install Lune** following the main README instructions
2. **Clone your fork**
   ```bash
   git clone https://github.com/yourusername/roblox-script-exporter.git
   ```
3. **Test the script**
   ```bash
   lune run export-scripts.lua test-file.rbxl
   ```

## 📋 Areas for Contribution

### High Priority
- **Performance improvements** for large place files
- **Better error messages** and user feedback
- **Additional export formats** (JSON, XML, etc.)
- **GUI wrapper** for non-technical users

### Medium Priority
- **Configuration file** support
- **Selective export** (specific services/scripts)
- **Diff tool** for comparing exports
- **Documentation improvements**

### Low Priority
- **Plugin version** for Roblox Studio
- **Batch processing** for multiple files
- **Integration scripts** for CI/CD
- **Additional metadata** preservation

## 🐛 Debugging

### Common Development Issues

**Script not finding certain instances:**
- Check the service priority order in CONFIG
- Verify the instance hierarchy
- Add debug prints to trace execution

**Performance issues:**
- Profile with large files
- Check for infinite loops in tree traversal
- Optimize recursive function calls

**File system errors:**
- Test path sanitization
- Verify directory creation
- Handle permission issues gracefully

### Debug Mode

Add this to the beginning of `main()` for verbose output:
```lua
local DEBUG = true
local function debugPrint(...)
    if DEBUG then
        print("[DEBUG]", ...)
    end
end
```

## 📚 Resources

- [Lune Documentation](https://lune-org.github.io/docs)
- [Roblox API Reference](https://create.roblox.com/docs/reference/engine)
- [Lua Style Guide](https://lua-users.org/wiki/LuaStyleGuide)

## 🏆 Recognition

Contributors will be recognized in:
- README.md acknowledgments
- Release notes for significant contributions
- GitHub contributors section

## 📞 Getting Help

- **GitHub Issues** - For bugs and feature requests
- **GitHub Discussions** - For questions and general discussion
- **Discord** - (If community Discord is available)

## 📄 License

By contributing, you agree that your contributions will be licensed under the same MIT License that covers the project.

Thank you for helping make this tool better for the Roblox development community! 🚀
