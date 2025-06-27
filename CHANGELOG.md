# Changelog

All notable changes to the Roblox Script Exporter will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial public release
- Complete script export functionality
- Nested script support with `_contents` folders
- Rich metadata preservation in file headers
- Configurable service processing
- Cross-platform compatibility

### Features
- Export Server Scripts as `.server.lua`
- Export Local Scripts as `.client.lua`
- Export Module Scripts as `.lua`
- Automatic directory structure creation
- Script property preservation
- Path sanitization for filesystem compatibility
- Export statistics and error reporting

### Documentation
- Comprehensive README with usage examples
- Contributing guidelines
- MIT License
- Changelog (this file)

## [1.0.0] - 2025-06-27

### Added
- Initial version of the Roblox Script Exporter
- Support for .rbxl file processing
- Service-based organization
- Metadata-rich export headers
- Configurable export settings
- Error handling and reporting
- Project information generation

### Core Features
- **Complete Export**: All script types from Roblox place files
- **Smart Organization**: Maintains service hierarchy
- **Nested Scripts**: Special handling for scripts inside scripts
- **Rich Headers**: Metadata preservation in exported files
- **Clean Paths**: Sanitized file and folder names
- **Statistics**: Export summary with counts and errors

### Technical Details
- Built with Lune runtime
- Lua 5.1+ compatible
- Cross-platform support (Windows, macOS, Linux)
- Configurable via code modifications
- Recursive tree traversal with depth limits
- Memory-efficient processing

---

## Version History

**Version 1.0.0** - Initial release with core functionality
- Full script export capability
- Service-based organization
- Nested script support
- Metadata preservation
- Cross-platform compatibility

---

## Future Roadmap

### Planned Features
- [ ] Configuration file support (TOML/JSON)
- [ ] Selective export options
- [ ] GUI wrapper for easier use
- [ ] Batch processing capabilities
- [ ] Export format options (JSON, XML)
- [ ] Roblox Studio plugin version
- [ ] Incremental export (only changed files)
- [ ] Integration with version control workflows

### Performance Improvements
- [ ] Parallel processing for large files
- [ ] Memory usage optimization
- [ ] Progress indicators for long operations
- [ ] Streaming export for very large projects

### User Experience
- [ ] Better error messages with suggestions
- [ ] Interactive configuration setup
- [ ] Export preview before processing
- [ ] Undo/rollback functionality

---

*Note: This project follows semantic versioning. Breaking changes will increment the major version, new features will increment the minor version, and bug fixes will increment the patch version.*
